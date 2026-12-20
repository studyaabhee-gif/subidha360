package review

import (
	"context"
	"errors"
	"fmt"
	"net/http"
	"slices"
	"strings"
	"time"
	"unicode/utf8"

	"go.mongodb.org/mongo-driver/v2/bson"
	"go.mongodb.org/mongo-driver/v2/mongo"

	"subidha360/backend/internal/apperr"
	"subidha360/backend/internal/auth"
	"subidha360/backend/internal/job"
	"subidha360/backend/internal/platform/httpx"
	"subidha360/backend/internal/platform/mongodb"
	"subidha360/backend/internal/safety"
)

// Problems a provider can tick when privately rating a customer.
const (
	TagNoShow       = "no_show"
	TagDifferentJob = "different_job"
	TagRude         = "rude"
	TagUnsafe       = "unsafe"
	TagOffPlatform  = "off_platform"
)

// CustomerTags are the problems a provider can report, in the order shown.
var CustomerTags = []string{TagNoShow, TagDifferentJob, TagRude, TagUnsafe, TagOffPlatform}

// customerTagText describes each problem for the admin flag.
var customerTagText = map[string]string{
	TagNoShow:       "not home at the agreed time",
	TagDifferentJob: "the job was different from the post",
	TagRude:         "rude or abusive",
	TagUnsafe:       "felt unsafe",
	TagOffPlatform:  "asked to pay outside the app",
}

const (
	maxNoteLength = 300
	// problemWindow and repeatProviders decide when problems count as a
	// pattern: this many different providers within this time.
	problemWindow   = 180 * 24 * time.Hour
	repeatProviders = 2
)

// CustomerRating is what a provider privately thinks of a customer after a
// job. Customers never see it; admins use it to spot people who put
// providers at risk. The job ID is the _id, so each job has at most one.
type CustomerRating struct {
	JobID      string    `bson:"_id" json:"job_id"`
	ProviderID string    `bson:"provider_id" json:"provider_id"`
	SeekerID   string    `bson:"seeker_id" json:"seeker_id"`
	Rating     int       `bson:"rating" json:"rating"`
	Tags       []string  `bson:"tags" json:"tags"`
	Note       string    `bson:"note,omitempty" json:"note,omitempty"`
	CreatedAt  time.Time `bson:"created_at" json:"created_at"`
}

// Problem reports whether the rating describes something going wrong.
func (r *CustomerRating) Problem() bool {
	return r.Rating <= 2 || len(r.Tags) > 0
}

// CustomerInput is a provider's private rating of a customer.
type CustomerInput struct {
	Rating int      `json:"rating"`
	Tags   []string `json:"tags"`
	Note   string   `json:"note"`
}

// RateCustomer records a provider's private rating of the customer on a
// finished or cancelled job, once. A provider who felt unsafe, or problems
// reported by several providers, raise a flag for admins.
func (s *Service) RateCustomer(ctx context.Context, providerID, jobID string, in CustomerInput) (*CustomerRating, error) {
	if in.Rating < 1 || in.Rating > 5 {
		return nil, apperr.BadRequest("invalid_rating", "rating must be from 1 to 5")
	}
	tags := []string{}
	for _, tag := range in.Tags {
		if !slices.Contains(CustomerTags, tag) {
			return nil, apperr.BadRequest("invalid_tag", "unknown problem")
		}
		if !slices.Contains(tags, tag) {
			tags = append(tags, tag)
		}
	}
	note := strings.TrimSpace(in.Note)
	if utf8.RuneCountInString(note) > maxNoteLength {
		return nil, apperr.BadRequest("invalid_note", "keep the note under 300 characters")
	}
	j, err := s.jobs.Party(ctx, providerID, jobID)
	if err != nil {
		return nil, err
	}
	if j.ProviderID != providerID {
		return nil, apperr.NotFound("job_not_found", "job not found")
	}
	if j.Status != job.StatusCompleted && j.Status != job.StatusCancelled {
		return nil, apperr.Conflict("cannot_rate_yet", "you can rate the customer once the job is finished or cancelled")
	}
	r := &CustomerRating{JobID: jobID, ProviderID: providerID, SeekerID: j.SeekerID, Rating: in.Rating, Tags: tags, Note: note, CreatedAt: time.Now().UTC()}
	err = mongodb.Tx(ctx, s.client, func(ctx context.Context) error {
		_, err := s.customers.InsertOne(ctx, r)
		if mongo.IsDuplicateKeyError(err) {
			return apperr.Conflict("already_rated", "you have already rated this customer for this job")
		}
		if err != nil {
			return fmt.Errorf("insert customer rating: %w", err)
		}
		return s.checkCustomer(ctx, r)
	})
	if err != nil {
		return nil, err
	}
	return r, nil
}

// checkCustomer flags a customer for admins when a provider felt unsafe, or
// when several providers have reported problems with them recently.
func (s *Service) checkCustomer(ctx context.Context, r *CustomerRating) error {
	if !r.Problem() {
		return nil
	}
	providers := 1
	if !slices.Contains(r.Tags, TagUnsafe) {
		var ids []string
		err := s.customers.Distinct(ctx, "provider_id", bson.M{
			"seeker_id":  r.SeekerID,
			"created_at": bson.M{"$gte": r.CreatedAt.Add(-problemWindow)},
			"$or":        bson.A{bson.M{"rating": bson.M{"$lte": 2}}, bson.M{"tags.0": bson.M{"$exists": true}}},
		}).Decode(&ids)
		if err != nil {
			return fmt.Errorf("count problem ratings: %w", err)
		}
		if len(ids) < repeatProviders {
			return nil
		}
		providers = len(ids)
	}
	var b strings.Builder
	if providers > 1 {
		fmt.Fprintf(&b, "%d different providers reported problems with this customer in the last 6 months. ", providers)
	}
	fmt.Fprintf(&b, "Latest: rated %d out of 5", r.Rating)
	for _, tag := range r.Tags {
		b.WriteString("; " + customerTagText[tag])
	}
	b.WriteString(".")
	if r.Note != "" {
		b.WriteString(" Note: " + r.Note)
	}
	return s.safety.Raise(ctx, r.SeekerID, r.JobID, safety.ReasonCustomerRatings, b.String(), "customer:"+r.JobID)
}

// MyCustomerRating returns the rating a provider gave on a job.
func (s *Service) MyCustomerRating(ctx context.Context, providerID, jobID string) (*CustomerRating, error) {
	var r CustomerRating
	err := s.customers.FindOne(ctx, bson.M{"_id": jobID, "provider_id": providerID}).Decode(&r)
	if errors.Is(err, mongo.ErrNoDocuments) {
		return nil, apperr.NotFound("not_rated", "you have not rated this customer")
	}
	if err != nil {
		return nil, fmt.Errorf("load customer rating: %w", err)
	}
	return &r, nil
}

func (s *Service) customerRoutes(mux *http.ServeMux, a *auth.Service) {
	mux.Handle("GET /v1/jobs/{id}/customer-rating", a.Require(s.handleMyCustomerRating))
	mux.Handle("POST /v1/jobs/{id}/customer-rating", a.Require(s.handleRateCustomer))
}

func (s *Service) handleMyCustomerRating(w http.ResponseWriter, r *http.Request) {
	rating, err := s.MyCustomerRating(r.Context(), auth.UserID(r.Context()), r.PathValue("id"))
	if err != nil {
		httpx.Error(w, err)
		return
	}
	httpx.JSON(w, http.StatusOK, rating)
}

func (s *Service) handleRateCustomer(w http.ResponseWriter, r *http.Request) {
	var in CustomerInput
	if err := httpx.Decode(w, r, &in); err != nil {
		httpx.Error(w, err)
		return
	}
	rating, err := s.RateCustomer(r.Context(), auth.UserID(r.Context()), r.PathValue("id"), in)
	if err != nil {
		httpx.Error(w, err)
		return
	}
	httpx.JSON(w, http.StatusCreated, rating)
}
