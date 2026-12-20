// Package repeat posts a customer's regular job again on a schedule, such as
// weekly cleaning or a monthly AC service. Each visit is posted as an
// ordinary job two days ahead, with the last provider asked directly. The
// customer still accepts a bid each time, so no money moves without them.
package repeat

import (
	"context"
	"errors"
	"fmt"
	"log/slog"
	"slices"
	"time"

	"github.com/google/uuid"
	"go.mongodb.org/mongo-driver/v2/bson"
	"go.mongodb.org/mongo-driver/v2/mongo"
	"go.mongodb.org/mongo-driver/v2/mongo/options"

	"subidha360/backend/internal/apperr"
	"subidha360/backend/internal/job"
	"subidha360/backend/internal/notify"
	"subidha360/backend/internal/platform/mongodb"
	"subidha360/backend/internal/user"
)

// How often a plan repeats.
const (
	Weekly      = "weekly"
	Fortnightly = "fortnightly"
	Monthly     = "monthly"
)

var everies = []string{Weekly, Fortnightly, Monthly}

const (
	// postDaysAhead is how long before the visit its job is posted, so
	// providers have time to bid.
	postDaysAhead = 2
	// postHour is the hour in Nepal the job is posted, when providers are
	// awake to see it.
	postHour = 9
	// maxPlans keeps the list to what one household needs.
	maxPlans = 10
	// maxFirstDays is how far ahead the first visit can be.
	maxFirstDays = 60
	sweepBatch   = 200
)

// Notification types.
const (
	NotePosted = "repeat.posted"
	NotePaused = "repeat.paused"
)

var nepal = time.FixedZone("NPT", 5*3600+45*60)

// Plan is one regular booking.
type Plan struct {
	ID          string `bson:"_id" json:"id"`
	SeekerID    string `bson:"seeker_id" json:"-"`
	SourceJobID string `bson:"source_job_id" json:"source_job_id"`
	// ProviderID is who did the first job, asked first each time.
	ProviderID  string  `bson:"provider_id,omitempty" json:"provider_id,omitempty"`
	CategoryID  int     `bson:"category_id" json:"category_id"`
	ServiceID   string  `bson:"service_id,omitempty" json:"service_id,omitempty"`
	Description string  `bson:"description" json:"description"`
	Address     string  `bson:"address" json:"address"`
	Lat         float64 `bson:"lat" json:"-"`
	Lng         float64 `bson:"lng" json:"-"`
	Every       string  `bson:"every" json:"every"`
	Slot        string  `bson:"slot" json:"slot"`
	// Day is the day of the month a monthly plan keeps to, so a plan
	// started on the 31st comes back to the 31st after a short month.
	Day int `bson:"day" json:"-"`
	// NextDate (YYYY-MM-DD, Nepal) is the next visit not yet posted.
	NextDate string `bson:"next_date" json:"next_date"`
	// PostAt is when that visit's job is posted.
	PostAt       time.Time `bson:"post_at" json:"-"`
	Paused       bool      `bson:"paused" json:"paused"`
	PausedReason string    `bson:"paused_reason,omitempty" json:"paused_reason,omitempty"`
	LastJobID    string    `bson:"last_job_id,omitempty" json:"last_job_id,omitempty"`
	Posted       int       `bson:"posted" json:"posted"`
	CreatedAt    time.Time `bson:"created_at" json:"created_at"`
	UpdatedAt    time.Time `bson:"updated_at" json:"updated_at"`
	// Provider is filled in when listing, and never stored.
	Provider *user.PublicProfile `bson:"-" json:"provider,omitempty"`
}

type Service struct {
	client *mongo.Client
	plans  *mongo.Collection
	jobs   *job.Service
	users  *user.Repo
	notify *notify.Service
}

func NewService(client *mongo.Client, db *mongo.Database, jobs *job.Service, users *user.Repo, n *notify.Service) *Service {
	return &Service{client: client, plans: db.Collection(mongodb.RepeatPlans), jobs: jobs, users: users, notify: n}
}

var errNotFound = apperr.NotFound("repeat_not_found", "regular booking not found")

func parseDay(date string) (time.Time, error) {
	return time.ParseInLocation(time.DateOnly, date, nepal)
}

// next is the visit after date.
func next(every string, date time.Time, day int) time.Time {
	switch every {
	case Weekly:
		return date.AddDate(0, 0, 7)
	case Fortnightly:
		return date.AddDate(0, 0, 14)
	}
	first := time.Date(date.Year(), date.Month()+1, 1, 0, 0, 0, 0, nepal)
	last := first.AddDate(0, 1, -1).Day()
	return time.Date(first.Year(), first.Month(), min(day, last), 0, 0, 0, 0, nepal)
}

// postAt is when the job for a visit on date is posted.
func postAt(date time.Time) time.Time {
	return time.Date(date.Year(), date.Month(), date.Day()-postDaysAhead, postHour, 0, 0, 0, nepal).UTC()
}

func today(now time.Time) time.Time {
	n := now.In(nepal)
	return time.Date(n.Year(), n.Month(), n.Day(), 0, 0, 0, 0, nepal)
}

// CreateInput sets up a plan from a finished job.
type CreateInput struct {
	Every     string `json:"every"`
	FirstDate string `json:"first_date"`
	Slot      string `json:"slot"`
}

// Create starts a regular booking copied from one of the customer's
// completed jobs.
func (s *Service) Create(ctx context.Context, seekerID, jobID string, in CreateInput) (*Plan, error) {
	if !slices.Contains(everies, in.Every) {
		return nil, apperr.BadRequest("invalid_every", "choose weekly, every two weeks or monthly")
	}
	if !slices.Contains(job.Slots, in.Slot) {
		return nil, apperr.BadRequest("invalid_schedule", "choose a valid time window")
	}
	now := time.Now().UTC()
	first, err := parseDay(in.FirstDate)
	if err != nil || !first.After(today(now)) || first.After(today(now).AddDate(0, 0, maxFirstDays)) {
		return nil, apperr.BadRequest("invalid_first_date", "choose a first visit between tomorrow and two months from now")
	}
	j, err := s.jobs.Load(ctx, jobID)
	if err != nil {
		return nil, err
	}
	if j.SeekerID != seekerID {
		return nil, apperr.NotFound("job_not_found", "job not found")
	}
	if j.Status != job.StatusCompleted {
		return nil, apperr.Conflict("job_not_completed", "only a finished job can be repeated")
	}
	n, err := s.plans.CountDocuments(ctx, bson.M{"seeker_id": seekerID})
	if err != nil {
		return nil, fmt.Errorf("count plans: %w", err)
	}
	if n >= maxPlans {
		return nil, apperr.Conflict("too_many_repeats", "stop a regular booking before adding another")
	}
	p := &Plan{
		ID:          uuid.NewString(),
		SeekerID:    seekerID,
		SourceJobID: j.ID,
		ProviderID:  j.ProviderID,
		CategoryID:  j.CategoryID,
		ServiceID:   j.ServiceID,
		Description: j.Description,
		Address:     j.Address,
		Lat:         j.JobLocation.Coordinates[1],
		Lng:         j.JobLocation.Coordinates[0],
		Every:       in.Every,
		Slot:        in.Slot,
		Day:         first.Day(),
		NextDate:    in.FirstDate,
		PostAt:      postAt(first),
		CreatedAt:   now,
		UpdatedAt:   now,
	}
	if _, err := s.plans.InsertOne(ctx, p); err != nil {
		if mongo.IsDuplicateKeyError(err) {
			return nil, apperr.Conflict("already_repeating", "this job already repeats; change it under Regular bookings")
		}
		return nil, fmt.Errorf("insert plan: %w", err)
	}
	return p, nil
}

func (s *Service) mine(ctx context.Context, seekerID, id string) (*Plan, error) {
	var p Plan
	err := s.plans.FindOne(ctx, bson.M{"_id": id, "seeker_id": seekerID}).Decode(&p)
	if errors.Is(err, mongo.ErrNoDocuments) {
		return nil, errNotFound
	}
	if err != nil {
		return nil, fmt.Errorf("load plan: %w", err)
	}
	return &p, nil
}

// List returns the customer's plans, soonest visit first.
func (s *Service) List(ctx context.Context, seekerID string) ([]Plan, error) {
	cur, err := s.plans.Find(ctx, bson.M{"seeker_id": seekerID}, options.Find().SetSort(bson.D{{Key: "next_date", Value: 1}}))
	if err != nil {
		return nil, fmt.Errorf("find plans: %w", err)
	}
	rows := []Plan{}
	if err := cur.All(ctx, &rows); err != nil {
		return nil, fmt.Errorf("read plans: %w", err)
	}
	ids := []string{}
	for _, p := range rows {
		if p.ProviderID != "" {
			ids = append(ids, p.ProviderID)
		}
	}
	if len(ids) > 0 {
		profiles, err := s.users.PublicProfiles(ctx, ids)
		if err != nil {
			return nil, err
		}
		for i := range rows {
			if p, ok := profiles[rows[i].ProviderID]; ok {
				rows[i].Provider = &p
			}
		}
	}
	return rows, nil
}

// Get returns one of the customer's plans.
func (s *Service) Get(ctx context.Context, seekerID, id string) (*Plan, error) {
	return s.mine(ctx, seekerID, id)
}

// FromJob returns the plan started from a job, if there is one.
func (s *Service) FromJob(ctx context.Context, seekerID, jobID string) (*Plan, error) {
	var p Plan
	err := s.plans.FindOne(ctx, bson.M{"source_job_id": jobID, "seeker_id": seekerID}).Decode(&p)
	if errors.Is(err, mongo.ErrNoDocuments) {
		return nil, errNotFound
	}
	if err != nil {
		return nil, fmt.Errorf("load plan: %w", err)
	}
	return &p, nil
}

// SetPaused stops or restarts a plan. Restarting skips visits whose date
// has passed or is too close to post, so nothing is booked at short notice.
func (s *Service) SetPaused(ctx context.Context, seekerID, id string, paused bool) (*Plan, error) {
	p, err := s.mine(ctx, seekerID, id)
	if err != nil {
		return nil, err
	}
	now := time.Now().UTC()
	set := bson.M{"paused": paused, "updated_at": now}
	update := bson.M{"$set": set}
	if !paused {
		update["$unset"] = bson.M{"paused_reason": ""}
		date, err := parseDay(p.NextDate)
		if err != nil {
			return nil, fmt.Errorf("plan date: %w", err)
		}
		for postAt(date).Before(now) {
			date = next(p.Every, date, p.Day)
		}
		set["next_date"] = date.Format(time.DateOnly)
		set["post_at"] = postAt(date)
	}
	if _, err := s.plans.UpdateOne(ctx, bson.M{"_id": id, "seeker_id": seekerID}, update); err != nil {
		return nil, fmt.Errorf("pause plan: %w", err)
	}
	return s.mine(ctx, seekerID, id)
}

// Skip moves the next visit on by one step, such as a week away from home.
func (s *Service) Skip(ctx context.Context, seekerID, id string) (*Plan, error) {
	p, err := s.mine(ctx, seekerID, id)
	if err != nil {
		return nil, err
	}
	date, err := parseDay(p.NextDate)
	if err != nil {
		return nil, fmt.Errorf("plan date: %w", err)
	}
	date = next(p.Every, date, p.Day)
	res, err := s.plans.UpdateOne(ctx, bson.M{"_id": id, "seeker_id": seekerID, "next_date": p.NextDate}, bson.M{"$set": bson.M{
		"next_date": date.Format(time.DateOnly), "post_at": postAt(date), "updated_at": time.Now().UTC(),
	}})
	if err != nil {
		return nil, fmt.Errorf("skip visit: %w", err)
	}
	if res.MatchedCount == 0 {
		return nil, apperr.Conflict("visit_posted", "that visit was just posted; cancel its job instead")
	}
	return s.mine(ctx, seekerID, id)
}

// Delete stops a plan for good. Jobs it already posted stay.
func (s *Service) Delete(ctx context.Context, seekerID, id string) error {
	res, err := s.plans.DeleteOne(ctx, bson.M{"_id": id, "seeker_id": seekerID})
	if err != nil {
		return fmt.Errorf("delete plan: %w", err)
	}
	if res.DeletedCount == 0 {
		return errNotFound
	}
	return nil
}

// ForgetUser removes a deleted account's plans, and stops asking it first
// on anyone else's.
func (s *Service) ForgetUser(ctx context.Context, id string) error {
	if _, err := s.plans.DeleteMany(ctx, bson.M{"seeker_id": id}); err != nil {
		return fmt.Errorf("delete plans: %w", err)
	}
	if _, err := s.plans.UpdateMany(ctx, bson.M{"provider_id": id}, bson.M{"$unset": bson.M{"provider_id": ""}}); err != nil {
		return fmt.Errorf("clear plan provider: %w", err)
	}
	return nil
}

// Run posts due visits on an interval until ctx is cancelled.
func (s *Service) Run(ctx context.Context, interval time.Duration) {
	ticker := time.NewTicker(interval)
	defer ticker.Stop()
	for {
		select {
		case <-ctx.Done():
			return
		case now := <-ticker.C:
			if err := s.Sweep(ctx, now.UTC()); err != nil {
				slog.Error("post regular bookings", "err", err)
			}
		}
	}
}

// Sweep posts every visit that is due. Each plan is moved on before its job
// is posted, in one transaction, so a visit is never posted twice.
func (s *Service) Sweep(ctx context.Context, now time.Time) error {
	cur, err := s.plans.Find(ctx, bson.M{"paused": false, "post_at": bson.M{"$lte": now}},
		options.Find().SetSort(bson.D{{Key: "post_at", Value: 1}}).SetLimit(sweepBatch))
	if err != nil {
		return fmt.Errorf("find due plans: %w", err)
	}
	var due []Plan
	if err := cur.All(ctx, &due); err != nil {
		return fmt.Errorf("read due plans: %w", err)
	}
	var errs []error
	for i := range due {
		if err := s.post(ctx, &due[i], now); err != nil {
			errs = append(errs, fmt.Errorf("plan %s: %w", due[i].ID, err))
		}
	}
	return errors.Join(errs...)
}

func (s *Service) post(ctx context.Context, p *Plan, now time.Time) error {
	date, err := parseDay(p.NextDate)
	if err != nil {
		return fmt.Errorf("plan date: %w", err)
	}
	// A visit whose day has come and gone, say after the server was down,
	// is skipped rather than booked in the past.
	stale := date.Before(today(now))
	following := next(p.Every, date, p.Day)
	if stale {
		for postAt(following).Before(now) {
			following = next(p.Every, following, p.Day)
		}
	}
	seeker, err := s.users.Get(ctx, p.SeekerID)
	if err != nil {
		return err
	}
	err = mongodb.Tx(ctx, s.client, func(ctx context.Context) error {
		res, err := s.plans.UpdateOne(ctx,
			bson.M{"_id": p.ID, "paused": false, "next_date": p.NextDate},
			bson.M{"$set": bson.M{"next_date": following.Format(time.DateOnly), "post_at": postAt(following), "updated_at": now}})
		if err != nil {
			return fmt.Errorf("move plan on: %w", err)
		}
		if res.MatchedCount == 0 || stale || seeker.Suspension != nil {
			// Another instance got here first, or there is nothing to post.
			return nil
		}
		in := job.CreateInput{
			CategoryID:          p.CategoryID,
			ServiceID:           p.ServiceID,
			Description:         p.Description,
			Address:             p.Address,
			Lat:                 p.Lat,
			Lng:                 p.Lng,
			PreferredDate:       p.NextDate,
			PreferredSlot:       p.Slot,
			PreferredProviderID: p.ProviderID,
			RepeatID:            p.ID,
		}
		j, err := s.jobs.Create(ctx, p.SeekerID, in)
		var e *apperr.Error
		if errors.As(err, &e) && (e.Code == "invalid_provider" || e.Code == "provider_not_verified") {
			// The usual provider can't be asked this time; everyone nearby
			// still can.
			in.PreferredProviderID = ""
			j, err = s.jobs.Create(ctx, p.SeekerID, in)
		}
		if err != nil {
			return err
		}
		if _, err := s.plans.UpdateOne(ctx, bson.M{"_id": p.ID},
			bson.M{"$set": bson.M{"last_job_id": j.ID}, "$inc": bson.M{"posted": 1}}); err != nil {
			return fmt.Errorf("record posted job: %w", err)
		}
		return s.notify.Enqueue(ctx, notify.Message{
			UserID: p.SeekerID, JobID: j.ID, Type: NotePosted,
			Title: "Your regular booking is posted",
			Body:  postedBody(p, j, date),
		})
	})
	var e *apperr.Error
	if errors.As(err, &e) {
		// The job itself was refused, such as a service no longer offered.
		// Stop the plan and say why, rather than failing every sweep.
		return s.pause(ctx, p, e.Message, now)
	}
	return err
}

func postedBody(p *Plan, j *job.Job, date time.Time) string {
	when := date.Format("Mon 2 Jan") + ", " + p.Slot
	if p.ProviderID != "" && slices.Contains(j.EligibleProviderIDs, p.ProviderID) {
		return "Your visit on " + when + " is posted, and your usual provider was asked first. Accept a bid to confirm it."
	}
	return "Your visit on " + when + " is posted. Accept a bid to confirm it."
}

func (s *Service) pause(ctx context.Context, p *Plan, reason string, now time.Time) error {
	_, err := s.plans.UpdateOne(ctx, bson.M{"_id": p.ID}, bson.M{"$set": bson.M{
		"paused": true, "paused_reason": reason, "updated_at": now,
	}})
	if err != nil {
		return fmt.Errorf("pause plan: %w", err)
	}
	return s.notify.Enqueue(ctx, notify.Message{
		UserID: p.SeekerID, Type: NotePaused,
		Title: "Regular booking paused",
		Body:  "We couldn't post your next visit: " + reason + ". Change it or restart it under Regular bookings.",
	})
}
