package job

import (
	"context"
	"errors"
	"fmt"
	"net/http"
	"slices"
	"strings"
	"time"

	"go.mongodb.org/mongo-driver/v2/bson"
	"go.mongodb.org/mongo-driver/v2/mongo"

	"subidha360/backend/internal/apperr"
	"subidha360/backend/internal/auth"
	"subidha360/backend/internal/platform/httpx"
)

// A provider can be booked for one job per date and time window. Jobs wanted
// as soon as possible have no time, so they never clash.

var (
	// ErrTimeClash stops a provider bidding on, or taking, a job at a time
	// they are already booked.
	ErrTimeClash = apperr.Conflict("time_clash", "you already have a job booked for that time. Check your calendar")
	// errProviderBooked stops a customer booking a provider into a taken time.
	errProviderBooked = apperr.Conflict("provider_booked", "this provider is already booked for that time. Choose another bid, or change the time")
	// errMoveClash stops a customer moving a hired job onto a time their
	// provider has given to someone else.
	errMoveClash = apperr.Conflict("provider_booked", "your provider is already booked for that time. Choose another time, or message them")
)

// bookedStatuses are the jobs that hold a provider's time.
var bookedStatuses = []Status{StatusAccepted, StatusInProgress}

// clash returns the job holding a provider's time at date and slot, other
// than except, or nil when the time is free.
func (s *Service) clash(ctx context.Context, providerID, date, slot, except string) (*Job, error) {
	if date == "" || slot == "" {
		return nil, nil
	}
	var j Job
	err := s.jobs.FindOne(ctx, bson.M{
		"provider_id":    providerID,
		"status":         bson.M{"$in": bookedStatuses},
		"preferred_date": date,
		"preferred_slot": slot,
		"_id":            bson.M{"$ne": except},
	}).Decode(&j)
	if errors.Is(err, mongo.ErrNoDocuments) {
		return nil, nil
	}
	if err != nil {
		return nil, fmt.Errorf("find clash: %w", err)
	}
	return &j, nil
}

// book checks a provider is free for a job's time and claims it. It must run
// inside the transaction that books them: writing to the provider's record
// makes two bookings at once collide, so the second sees the first.
func (s *Service) book(ctx context.Context, providerID, date, slot, jobID string, taken error) error {
	if date == "" || slot == "" {
		return nil
	}
	if err := s.users.MarkBooked(ctx, providerID); err != nil {
		return err
	}
	other, err := s.clash(ctx, providerID, date, slot, jobID)
	if err != nil {
		return err
	}
	if other != nil {
		return taken
	}
	return nil
}

// Calendar lists the jobs a provider is booked for from a date on, soonest
// first, for their calendar. Jobs wanted as soon as possible come first.
func (s *Service) Calendar(ctx context.Context, providerID, from string) ([]Job, error) {
	return s.list(ctx, bson.M{
		"provider_id": providerID,
		"status":      bson.M{"$in": bookedStatuses},
		"$or": bson.A{
			bson.M{"preferred_date": bson.M{"$exists": false}},
			bson.M{"preferred_date": bson.M{"$gte": from}},
		},
	})
}

var nepalTime = time.FixedZone("NPT", 5*3600+45*60)

// sortCalendar puts jobs wanted as soon as possible first, then the rest by
// date and time window.
func sortCalendar(rows []Job) {
	key := func(j Job) string {
		if j.PreferredDate == "" {
			return ""
		}
		return j.PreferredDate + " " + j.PreferredSlot
	}
	slices.SortStableFunc(rows, func(a, b Job) int { return strings.Compare(key(a), key(b)) })
}

func (s *Service) handleCalendar(w http.ResponseWriter, r *http.Request) {
	today := time.Now().In(nepalTime).Format(time.DateOnly)
	rows, err := s.Calendar(r.Context(), auth.UserID(r.Context()), today)
	if err != nil {
		httpx.Error(w, err)
		return
	}
	sortCalendar(rows)
	httpx.JSON(w, http.StatusOK, rows)
}
