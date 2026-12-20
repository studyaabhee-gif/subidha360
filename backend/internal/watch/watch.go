// Package watch tells a customer when a saved provider is free: online,
// verified and not busy on a job. A customer asks once, hears once, and the
// request lapses after a week.
package watch

import (
	"context"
	"errors"
	"fmt"
	"log/slog"
	"net/http"
	"slices"
	"time"

	"go.mongodb.org/mongo-driver/v2/bson"
	"go.mongodb.org/mongo-driver/v2/mongo"
	"go.mongodb.org/mongo-driver/v2/mongo/options"

	"subidha360/backend/internal/apperr"
	"subidha360/backend/internal/auth"
	"subidha360/backend/internal/job"
	"subidha360/backend/internal/notify"
	"subidha360/backend/internal/platform/httpx"
	"subidha360/backend/internal/platform/mongodb"
	"subidha360/backend/internal/user"
)

// NoteFree is the notification a waiting customer gets.
const NoteFree = "provider.free"

// Lasts is how long a request to be told stays open.
const Lasts = 7 * 24 * time.Hour

// How a saved provider stands right now.
const (
	// Free is online, verified and not busy, so they could come soon.
	Free = "free"
	// Busy is working on a job now, or hired for one today.
	Busy = "busy"
	// Away is not taking jobs at the moment.
	Away = "away"
)

var nepal = time.FixedZone("NPT", 5*3600+45*60)

type watchDoc struct {
	ID         string    `bson:"_id"`
	SeekerID   string    `bson:"seeker_id"`
	ProviderID string    `bson:"provider_id"`
	CreatedAt  time.Time `bson:"created_at"`
	ExpiresAt  time.Time `bson:"expires_at"`
}

// Status is one saved provider's state, for the saved providers list.
type Status struct {
	ProviderID string `json:"provider_id"`
	State      string `json:"state"`
	// Watching means the customer will be told when they are free.
	Watching bool `json:"watching"`
}

type Service struct {
	watches *mongo.Collection
	jobs    *mongo.Collection
	users   *user.Repo
	notify  *notify.Service
}

func NewService(db *mongo.Database, users *user.Repo, n *notify.Service) *Service {
	return &Service{
		watches: db.Collection(mongodb.ProviderWatches),
		jobs:    db.Collection(mongodb.Jobs),
		users:   users,
		notify:  n,
	}
}

func watchID(seekerID, providerID string) string { return seekerID + ":" + providerID }

// busyFilter matches the jobs that keep a provider busy: work in progress,
// and work they were hired for that is due today or as soon as possible.
// A job booked for another day leaves them free today.
func busyFilter(now time.Time) bson.M {
	today := now.In(nepal).Format(time.DateOnly)
	return bson.M{"$or": bson.A{
		bson.M{"status": job.StatusInProgress},
		bson.M{"status": job.StatusAccepted, "preferred_date": bson.M{"$in": bson.A{nil, "", today}}},
	}}
}

// busyAmong returns which of these providers are busy now.
func (s *Service) busyAmong(ctx context.Context, ids []string, now time.Time) ([]string, error) {
	filter := busyFilter(now)
	filter["provider_id"] = bson.M{"$in": ids}
	var busy []string
	if err := s.jobs.Distinct(ctx, "provider_id", filter).Decode(&busy); err != nil {
		return nil, fmt.Errorf("busy providers: %w", err)
	}
	return busy, nil
}

func stateOf(p *user.User, busy []string) string {
	if p.ProviderProfile == nil || !p.ProviderProfile.IsOnline || !p.IsVerified {
		return Away
	}
	if slices.Contains(busy, p.ID) {
		return Busy
	}
	return Free
}

// Statuses reports each of a customer's saved providers.
func (s *Service) Statuses(ctx context.Context, seekerID string) ([]Status, error) {
	me, err := s.users.Get(ctx, seekerID)
	if err != nil {
		return nil, err
	}
	rows := []Status{}
	ids := me.FavoriteProviderIDs
	if len(ids) == 0 {
		return rows, nil
	}
	providers, err := s.users.GetMany(ctx, ids)
	if err != nil {
		return nil, err
	}
	now := time.Now()
	busy, err := s.busyAmong(ctx, ids, now)
	if err != nil {
		return nil, err
	}
	cur, err := s.watches.Find(ctx, bson.M{"seeker_id": seekerID, "expires_at": bson.M{"$gt": now}})
	if err != nil {
		return nil, fmt.Errorf("find watches: %w", err)
	}
	var watches []watchDoc
	if err := cur.All(ctx, &watches); err != nil {
		return nil, fmt.Errorf("read watches: %w", err)
	}
	for _, id := range ids {
		p, ok := providers[id]
		if !ok {
			continue
		}
		st := Status{ProviderID: id, State: stateOf(p, busy)}
		st.Watching = slices.ContainsFunc(watches, func(w watchDoc) bool { return w.ProviderID == id })
		rows = append(rows, st)
	}
	return rows, nil
}

// Watch asks to be told when a saved provider is next free.
func (s *Service) Watch(ctx context.Context, seekerID, providerID string) error {
	me, err := s.users.Get(ctx, seekerID)
	if err != nil {
		return err
	}
	if !slices.Contains(me.FavoriteProviderIDs, providerID) {
		return apperr.BadRequest("not_saved", "save this provider first")
	}
	p, err := s.users.Get(ctx, providerID)
	if err != nil {
		return err
	}
	now := time.Now().UTC()
	busy, err := s.busyAmong(ctx, []string{providerID}, now)
	if err != nil {
		return err
	}
	if stateOf(p, busy) == Free {
		return apperr.Conflict("provider_free", "they are free now, so you can book or message them straight away")
	}
	_, err = s.watches.UpdateOne(ctx, bson.M{"_id": watchID(seekerID, providerID)}, bson.M{
		"$set":         bson.M{"expires_at": now.Add(Lasts)},
		"$setOnInsert": bson.M{"seeker_id": seekerID, "provider_id": providerID, "created_at": now},
	}, options.UpdateOne().SetUpsert(true))
	if err != nil {
		return fmt.Errorf("save watch: %w", err)
	}
	return nil
}

// Unwatch stops waiting for a provider.
func (s *Service) Unwatch(ctx context.Context, seekerID, providerID string) error {
	if _, err := s.watches.DeleteOne(ctx, bson.M{"_id": watchID(seekerID, providerID)}); err != nil {
		return fmt.Errorf("delete watch: %w", err)
	}
	return nil
}

// Check tells everyone waiting for a provider, if the provider is free now.
// It runs when a provider comes online and when their job ends. Each
// waiting customer is told once: their request is removed as it is used.
func (s *Service) Check(ctx context.Context, providerID string) {
	if err := s.check(ctx, providerID, time.Now().UTC()); err != nil {
		slog.Error("tell customers a provider is free", "provider", providerID, "err", err)
	}
}

func (s *Service) check(ctx context.Context, providerID string, now time.Time) error {
	cur, err := s.watches.Find(ctx, bson.M{"provider_id": providerID, "expires_at": bson.M{"$gt": now}})
	if err != nil {
		return fmt.Errorf("find watches: %w", err)
	}
	var watches []watchDoc
	if err := cur.All(ctx, &watches); err != nil {
		return fmt.Errorf("read watches: %w", err)
	}
	if len(watches) == 0 {
		return nil
	}
	p, err := s.users.Get(ctx, providerID)
	if err != nil {
		return err
	}
	busy, err := s.busyAmong(ctx, []string{providerID}, now)
	if err != nil {
		return err
	}
	if stateOf(p, busy) != Free {
		return nil
	}
	name := p.Public().Name
	var errs []error
	for _, w := range watches {
		// Whoever removes the request sends the notice, so two checks at
		// once still send one.
		res, err := s.watches.DeleteOne(ctx, bson.M{"_id": w.ID})
		if err != nil {
			errs = append(errs, fmt.Errorf("use watch: %w", err))
			continue
		}
		if res.DeletedCount == 0 {
			continue
		}
		seeker, err := s.users.Get(ctx, w.SeekerID)
		if err != nil {
			errs = append(errs, err)
			continue
		}
		// Someone unsaved or blocked since is not mentioned.
		if !slices.Contains(seeker.FavoriteProviderIDs, providerID) {
			continue
		}
		errs = append(errs, s.notify.Enqueue(ctx, notify.Message{
			UserID: w.SeekerID,
			Type:   NoteFree,
			Title:  name + " is free now",
			Body:   "Your saved provider is taking jobs and isn't busy. Book them or send a message.",
		}))
	}
	return errors.Join(errs...)
}

// ForgetUser removes every request by or about a deleted account.
func (s *Service) ForgetUser(ctx context.Context, id string) error {
	_, err := s.watches.DeleteMany(ctx, bson.M{"$or": bson.A{bson.M{"seeker_id": id}, bson.M{"provider_id": id}}})
	if err != nil {
		return fmt.Errorf("delete watches: %w", err)
	}
	return nil
}

// Routes registers the saved-provider status endpoints.
func (s *Service) Routes(mux *http.ServeMux, a *auth.Service) {
	mux.Handle("GET /v1/me/favorites/status", a.Require(s.handleStatuses))
	mux.Handle("PUT /v1/me/favorites/{id}/watch", a.Require(s.handleWatch))
	mux.Handle("DELETE /v1/me/favorites/{id}/watch", a.Require(s.handleUnwatch))
}

func (s *Service) handleStatuses(w http.ResponseWriter, r *http.Request) {
	rows, err := s.Statuses(r.Context(), auth.UserID(r.Context()))
	if err != nil {
		httpx.Error(w, err)
		return
	}
	httpx.JSON(w, http.StatusOK, rows)
}

func (s *Service) handleWatch(w http.ResponseWriter, r *http.Request) {
	if err := s.Watch(r.Context(), auth.UserID(r.Context()), r.PathValue("id")); err != nil {
		httpx.Error(w, err)
		return
	}
	w.WriteHeader(http.StatusNoContent)
}

func (s *Service) handleUnwatch(w http.ResponseWriter, r *http.Request) {
	if err := s.Unwatch(r.Context(), auth.UserID(r.Context()), r.PathValue("id")); err != nil {
		httpx.Error(w, err)
		return
	}
	w.WriteHeader(http.StatusNoContent)
}
