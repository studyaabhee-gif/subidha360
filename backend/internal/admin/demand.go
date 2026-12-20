package admin

import (
	"context"
	"fmt"
	"math"
	"net/http"
	"strconv"
	"strings"
	"time"

	"go.mongodb.org/mongo-driver/v2/bson"

	"subidha360/backend/internal/apperr"
	"subidha360/backend/internal/catalog"
	"subidha360/backend/internal/geo"
	"subidha360/backend/internal/job"
	"subidha360/backend/internal/platform/httpx"
)

// The demand map groups recent requests into squares of cellDegrees, about
// 2 km across in Nepal, and shows where people asked for help and nobody
// could take it. That is where to recruit providers next.
const (
	cellDegrees = 0.02
	// maxCells keeps the map and the coverage lookups quick.
	maxCells = 300
)

// DemandCell is one square of the map.
type DemandCell struct {
	// Lat and Lng are the middle of the square.
	Lat float64 `json:"lat"`
	Lng float64 `json:"lng"`
	// Place is the commonest address given there, to name the area.
	Place string `json:"place"`
	Jobs  int    `json:"jobs"`
	// Unmatched jobs ended without anyone being hired.
	Unmatched int `json:"unmatched"`
	// NoProviders jobs reached nobody at all: no provider covered the place.
	NoProviders int `json:"no_providers"`
	// Providers is how many verified providers cover the middle of the square
	// today, for the chosen service or any.
	Providers int `json:"providers"`
	// TopCategoryID is the service asked for most.
	TopCategoryID int `json:"top_category_id"`
}

// Demand is the map for a period.
type Demand struct {
	From        time.Time    `json:"from"`
	Days        int          `json:"days"`
	CategoryID  int          `json:"category_id,omitempty"`
	Jobs        int          `json:"jobs"`
	Unmatched   int          `json:"unmatched"`
	NoProviders int          `json:"no_providers"`
	Cells       []DemandCell `json:"cells"`
}

// unmatchedStatuses are how a job ends when nobody was hired.
var unmatchedStatuses = bson.A{job.StatusManualFallback, job.StatusExpired}

// Demand builds the map for the last days days, for one service or, with 0,
// every service.
func (s *Service) Demand(ctx context.Context, days, categoryID int) (*Demand, error) {
	if days < 1 || days > 365 {
		return nil, apperr.BadRequest("invalid_days", "choose between 1 and 365 days")
	}
	if categoryID != 0 && !catalog.ValidCategory(categoryID) {
		return nil, apperr.BadRequest("invalid_category", "choose a valid service category")
	}
	from := s.now().AddDate(0, 0, -days)
	match := bson.M{"created_at": bson.M{"$gte": from}}
	if categoryID != 0 {
		match["category_id"] = categoryID
	}
	cell := func(i int) bson.M {
		return bson.M{"$floor": bson.M{"$divide": bson.A{bson.M{"$arrayElemAt": bson.A{"$job_location.coordinates", i}}, cellDegrees}}}
	}
	cur, err := s.jobs.Aggregate(ctx, bson.A{
		bson.M{"$match": match},
		bson.M{"$project": bson.M{
			"x":        cell(0),
			"y":        cell(1),
			"category": "$category_id",
			"address":  "$address",
			"unmatched": bson.M{"$cond": bson.A{bson.M{"$and": bson.A{
				bson.M{"$in": bson.A{"$status", unmatchedStatuses}},
				bson.M{"$in": bson.A{bson.M{"$ifNull": bson.A{"$provider_id", ""}}, bson.A{""}}},
			}}, 1, 0}},
			"nobody": bson.M{"$cond": bson.A{bson.M{"$eq": bson.A{bson.M{"$size": bson.M{"$ifNull": bson.A{"$eligible_provider_ids", bson.A{}}}}, 0}}, 1, 0}},
		}},
		bson.M{"$group": bson.M{
			"_id":        bson.M{"x": "$x", "y": "$y"},
			"jobs":       bson.M{"$sum": 1},
			"unmatched":  bson.M{"$sum": "$unmatched"},
			"nobody":     bson.M{"$sum": "$nobody"},
			"categories": bson.M{"$push": "$category"},
			"addresses":  bson.M{"$push": "$address"},
		}},
		bson.M{"$sort": bson.D{{Key: "nobody", Value: -1}, {Key: "unmatched", Value: -1}, {Key: "jobs", Value: -1}}},
		bson.M{"$limit": maxCells},
	})
	if err != nil {
		return nil, fmt.Errorf("group demand: %w", err)
	}
	var rows []struct {
		ID struct {
			X float64 `bson:"x"`
			Y float64 `bson:"y"`
		} `bson:"_id"`
		Jobs       int      `bson:"jobs"`
		Unmatched  int      `bson:"unmatched"`
		Nobody     int      `bson:"nobody"`
		Categories []int    `bson:"categories"`
		Addresses  []string `bson:"addresses"`
	}
	if err := cur.All(ctx, &rows); err != nil {
		return nil, fmt.Errorf("read demand: %w", err)
	}
	d := &Demand{From: from, Days: days, CategoryID: categoryID, Cells: make([]DemandCell, 0, len(rows))}
	for _, r := range rows {
		c := DemandCell{
			Lat:           round((r.ID.Y + 0.5) * cellDegrees),
			Lng:           round((r.ID.X + 0.5) * cellDegrees),
			Jobs:          r.Jobs,
			Unmatched:     r.Unmatched,
			NoProviders:   r.Nobody,
			TopCategoryID: commonest(r.Categories),
			Place:         commonest(placeNames(r.Addresses)),
		}
		if c.Providers, err = s.providersCovering(ctx, c.Lat, c.Lng, categoryID); err != nil {
			return nil, err
		}
		d.Jobs += c.Jobs
		d.Unmatched += c.Unmatched
		d.NoProviders += c.NoProviders
		d.Cells = append(d.Cells, c)
	}
	return d, nil
}

// providersCovering counts verified, unsuspended providers whose service area
// takes in a point, whether or not they are online now.
func (s *Service) providersCovering(ctx context.Context, lat, lng float64, categoryID int) (int, error) {
	p, err := geo.NewPoint(lat, lng)
	if err != nil {
		return 0, err
	}
	filter := bson.M{
		"provider_profile.service_area": bson.M{"$geoIntersects": bson.M{"$geometry": p}},
		"is_verified":                   true,
		"suspension":                    bson.M{"$exists": false},
	}
	if categoryID != 0 {
		filter["provider_profile.category_ids"] = categoryID
	}
	n, err := s.users.CountDocuments(ctx, filter)
	if err != nil {
		return 0, fmt.Errorf("count covering providers: %w", err)
	}
	return int(n), nil
}

func round(v float64) float64 { return math.Round(v*1e4) / 1e4 }

// placeNames keeps the first part of each address, such as "Baneshwor" from
// "Baneshwor, Kathmandu", which names an area without a house.
func placeNames(addresses []string) []string {
	out := make([]string, 0, len(addresses))
	for _, a := range addresses {
		name, _, _ := strings.Cut(a, ",")
		if name = strings.TrimSpace(name); name != "" {
			out = append(out, name)
		}
	}
	return out
}

// commonest returns the value seen most, the first to get there on a tie, or
// the zero value for none.
func commonest[T comparable](values []T) T {
	counts := map[T]int{}
	var best T
	for _, v := range values {
		counts[v]++
		if counts[v] > counts[best] {
			best = v
		}
	}
	return best
}

func (s *Service) handleDemand(w http.ResponseWriter, r *http.Request) {
	q := r.URL.Query()
	days, categoryID := 30, 0
	var err error
	if v := q.Get("days"); v != "" {
		if days, err = strconv.Atoi(v); err != nil {
			httpx.Error(w, apperr.BadRequest("invalid_days", "choose between 1 and 365 days"))
			return
		}
	}
	if v := q.Get("category"); v != "" {
		if categoryID, err = strconv.Atoi(v); err != nil {
			httpx.Error(w, apperr.BadRequest("invalid_category", "choose a valid service category"))
			return
		}
	}
	d, err := s.Demand(r.Context(), days, categoryID)
	if err != nil {
		httpx.Error(w, err)
		return
	}
	httpx.JSON(w, http.StatusOK, d)
}
