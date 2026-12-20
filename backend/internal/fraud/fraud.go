// Package fraud looks for patterns that one bad booking would not show:
// someone who keeps cancelling after hiring or being hired, someone in dispute
// after dispute, and one phone running several accounts. It raises a flag for
// admins to review; it never blocks anyone by itself.
package fraud

import (
	"context"
	"fmt"
	"log/slog"
	"slices"
	"strings"
	"time"

	"go.mongodb.org/mongo-driver/v2/bson"
	"go.mongodb.org/mongo-driver/v2/mongo"
	"go.mongodb.org/mongo-driver/v2/mongo/options"

	"subidha360/backend/internal/platform/mongodb"
	"subidha360/backend/internal/safety"
)

// The thresholds. A family sharing a phone, or one unlucky month, stays under
// them; a pattern goes over.
const (
	CancelWindow  = 30 * 24 * time.Hour
	CancelLimit   = 3
	DisputeWindow = 60 * 24 * time.Hour
	DisputeLimit  = 3
	DeviceWindow  = 90 * 24 * time.Hour
	// DeviceLimit is how many accounts on one phone raise a flag. One
	// suspended account among them is enough with any other.
	DeviceLimit = 3
)

// Flagger records a flag; safety.Service does.
type Flagger interface {
	Raise(ctx context.Context, reportedID, jobID, reason, details, key string) error
}

type Service struct {
	jobs   *mongo.Collection
	users  *mongo.Collection
	logins *mongo.Collection
	flags  Flagger
}

func NewService(db *mongo.Database, flags Flagger) *Service {
	return &Service{
		jobs:   db.Collection(mongodb.Jobs),
		users:  db.Collection(mongodb.Users),
		logins: db.Collection(mongodb.DeviceLogins),
		flags:  flags,
	}
}

// SignedIn records that a user signed in on an app install. It never fails
// the sign-in; a lost record only means a weaker signal.
func (s *Service) SignedIn(ctx context.Context, userID, deviceID string) {
	now := time.Now().UTC()
	_, err := s.logins.UpdateOne(ctx,
		bson.M{"device_id": deviceID, "user_id": userID},
		bson.M{"$set": bson.M{"last_seen": now}, "$setOnInsert": bson.M{"first_seen": now}},
		options.UpdateOne().SetUpsert(true))
	if err != nil && !mongo.IsDuplicateKeyError(err) {
		slog.Error("record device sign-in", "err", err)
	}
}

// Forget removes a deleted account's sign-ins.
func (s *Service) Forget(ctx context.Context, userID string) error {
	if _, err := s.logins.DeleteMany(ctx, bson.M{"user_id": userID}); err != nil {
		return fmt.Errorf("forget sign-ins: %w", err)
	}
	return nil
}

// Run sweeps every interval until ctx ends.
func (s *Service) Run(ctx context.Context, interval time.Duration) {
	ticker := time.NewTicker(interval)
	defer ticker.Stop()
	for {
		select {
		case <-ctx.Done():
			return
		case now := <-ticker.C:
			if err := s.Sweep(ctx, now.UTC()); err != nil {
				slog.Error("fraud sweep", "err", err)
			}
		}
	}
}

// Sweep looks for every pattern and raises a flag for each new one.
func (s *Service) Sweep(ctx context.Context, now time.Time) error {
	for _, check := range []func(context.Context, time.Time) error{s.cancellations, s.disputes, s.devices} {
		if err := check(ctx, now); err != nil {
			return err
		}
	}
	return nil
}

// period numbers windows of the given length, so a pattern raises one flag
// per window rather than one per new event.
func period(now time.Time, window time.Duration) int64 {
	return now.Unix() / int64(window.Seconds())
}

type tally struct {
	UserID  string `bson:"_id"`
	Count   int    `bson:"count"`
	Raised  int    `bson:"raised"`
	LastJob string `bson:"last_job"`
}

func (s *Service) aggregate(ctx context.Context, pipeline bson.A) ([]tally, error) {
	cur, err := s.jobs.Aggregate(ctx, pipeline)
	if err != nil {
		return nil, fmt.Errorf("aggregate: %w", err)
	}
	var rows []tally
	if err := cur.All(ctx, &rows); err != nil {
		return nil, fmt.Errorf("read tally: %w", err)
	}
	return rows, nil
}

// cancellations flags people who cancelled CancelLimit or more jobs after a
// provider was hired, within CancelWindow. Cancelling an open job before
// anyone is hired costs nobody anything, so it does not count.
func (s *Service) cancellations(ctx context.Context, now time.Time) error {
	rows, err := s.aggregate(ctx, bson.A{
		bson.M{"$match": bson.M{
			"cancellation.at": bson.M{"$gte": now.Add(-CancelWindow)},
			"provider_id":     bson.M{"$nin": bson.A{nil, ""}},
			"$expr":           bson.M{"$in": bson.A{"$cancellation.cancelled_by", bson.A{"$seeker_id", "$provider_id"}}},
		}},
		bson.M{"$sort": bson.M{"cancellation.at": 1}},
		bson.M{"$group": bson.M{
			"_id":      "$cancellation.cancelled_by",
			"count":    bson.M{"$sum": 1},
			"last_job": bson.M{"$last": "$_id"},
		}},
		bson.M{"$match": bson.M{"count": bson.M{"$gte": CancelLimit}}},
	})
	if err != nil {
		return err
	}
	for _, r := range rows {
		details := fmt.Sprintf("Cancelled %d jobs after hiring or being hired in the last %d days.", r.Count, days(CancelWindow))
		key := fmt.Sprintf("fraud:cancellations:%s:%d", r.UserID, period(now, CancelWindow))
		if err := s.flags.Raise(ctx, r.UserID, r.LastJob, safety.ReasonRepeatCancellations, details, key); err != nil {
			return err
		}
	}
	return nil
}

// disputes flags people on either side of DisputeLimit or more disputes
// within DisputeWindow.
func (s *Service) disputes(ctx context.Context, now time.Time) error {
	party := func(field string) bson.M {
		return bson.M{"user": "$" + field, "raised": bson.M{"$eq": bson.A{"$dispute.raised_by", "$" + field}}}
	}
	rows, err := s.aggregate(ctx, bson.A{
		bson.M{"$match": bson.M{"dispute.at": bson.M{"$gte": now.Add(-DisputeWindow)}}},
		bson.M{"$sort": bson.M{"dispute.at": 1}},
		bson.M{"$project": bson.M{"parties": bson.A{party("seeker_id"), party("provider_id")}}},
		bson.M{"$unwind": "$parties"},
		bson.M{"$group": bson.M{
			"_id":      "$parties.user",
			"count":    bson.M{"$sum": 1},
			"raised":   bson.M{"$sum": bson.M{"$cond": bson.A{"$parties.raised", 1, 0}}},
			"last_job": bson.M{"$last": "$_id"},
		}},
		bson.M{"$match": bson.M{"count": bson.M{"$gte": DisputeLimit}, "_id": bson.M{"$nin": bson.A{nil, ""}}}},
	})
	if err != nil {
		return err
	}
	for _, r := range rows {
		details := fmt.Sprintf("In %d disputes in the last %d days, and raised %d of them.", r.Count, days(DisputeWindow), r.Raised)
		key := fmt.Sprintf("fraud:disputes:%s:%d", r.UserID, period(now, DisputeWindow))
		if err := s.flags.Raise(ctx, r.UserID, r.LastJob, safety.ReasonManyDisputes, details, key); err != nil {
			return err
		}
	}
	return nil
}

// Linked is another account that signed in on the same phone.
type Linked struct {
	ID        string    `bson:"_id" json:"id"`
	Name      string    `bson:"display_name" json:"name"`
	Phone     string    `bson:"phone_number" json:"phone"`
	Suspended bool      `bson:"-" json:"suspended"`
	LastSeen  time.Time `bson:"-" json:"last_seen"`
	// Suspension is only read to set Suspended.
	Suspension *struct{} `bson:"suspension,omitempty" json:"-"`
}

type deviceGroup struct {
	DeviceID string   `bson:"_id"`
	Users    []string `bson:"users"`
}

// devices flags accounts sharing a phone with DeviceLimit or more accounts, or
// with a suspended one, which is how a banned person comes back.
func (s *Service) devices(ctx context.Context, now time.Time) error {
	cur, err := s.logins.Aggregate(ctx, bson.A{
		bson.M{"$match": bson.M{"last_seen": bson.M{"$gte": now.Add(-DeviceWindow)}}},
		bson.M{"$group": bson.M{"_id": "$device_id", "users": bson.M{"$addToSet": "$user_id"}}},
		bson.M{"$match": bson.M{"users.1": bson.M{"$exists": true}}},
	})
	if err != nil {
		return fmt.Errorf("group devices: %w", err)
	}
	var groups []deviceGroup
	if err := cur.All(ctx, &groups); err != nil {
		return fmt.Errorf("read devices: %w", err)
	}
	for _, g := range groups {
		people, err := s.people(ctx, g.Users)
		if err != nil {
			return err
		}
		suspended := slices.ContainsFunc(people, func(p Linked) bool { return p.Suspended })
		if len(people) < DeviceLimit && !suspended {
			continue
		}
		for _, p := range people {
			if p.Suspended {
				continue
			}
			var others []string
			for _, o := range people {
				if o.ID != p.ID {
					others = append(others, describe(o))
				}
			}
			details := fmt.Sprintf("Signed in on the same phone as %d other accounts: %s.", len(others), strings.Join(others, "; "))
			key := fmt.Sprintf("fraud:device:%s:%s", g.DeviceID, p.ID)
			if err := s.flags.Raise(ctx, p.ID, "", safety.ReasonSharedDevice, details, key); err != nil {
				return err
			}
		}
	}
	return nil
}

func describe(p Linked) string {
	name := p.Name
	if name == "" {
		name = "No name"
	}
	out := name + ", " + p.Phone
	if p.Suspended {
		out += " (suspended)"
	}
	return out
}

func (s *Service) people(ctx context.Context, ids []string) ([]Linked, error) {
	cur, err := s.users.Find(ctx, bson.M{"_id": bson.M{"$in": ids}},
		options.Find().SetProjection(bson.M{"display_name": 1, "phone_number": 1, "suspension": 1}).
			SetSort(bson.D{{Key: "created_at", Value: 1}}))
	if err != nil {
		return nil, fmt.Errorf("find people: %w", err)
	}
	var rows []Linked
	if err := cur.All(ctx, &rows); err != nil {
		return nil, fmt.Errorf("read people: %w", err)
	}
	for i := range rows {
		rows[i].Suspended = rows[i].Suspension != nil
	}
	return rows, nil
}

// LinkedAccounts lists the other accounts that signed in on any phone this
// user did, most recently seen first, for the admin's view of a person.
func (s *Service) LinkedAccounts(ctx context.Context, userID string) ([]Linked, error) {
	cur, err := s.logins.Find(ctx, bson.M{"user_id": userID}, options.Find().SetProjection(bson.M{"device_id": 1}))
	if err != nil {
		return nil, fmt.Errorf("find devices: %w", err)
	}
	var mine []struct {
		DeviceID string `bson:"device_id"`
	}
	if err := cur.All(ctx, &mine); err != nil {
		return nil, fmt.Errorf("read devices: %w", err)
	}
	if len(mine) == 0 {
		return []Linked{}, nil
	}
	devices := make([]string, len(mine))
	for i, d := range mine {
		devices[i] = d.DeviceID
	}
	cur, err = s.logins.Find(ctx, bson.M{"device_id": bson.M{"$in": devices}, "user_id": bson.M{"$ne": userID}})
	if err != nil {
		return nil, fmt.Errorf("find linked: %w", err)
	}
	var others []struct {
		UserID   string    `bson:"user_id"`
		LastSeen time.Time `bson:"last_seen"`
	}
	if err := cur.All(ctx, &others); err != nil {
		return nil, fmt.Errorf("read linked: %w", err)
	}
	seen := map[string]time.Time{}
	for _, o := range others {
		if o.LastSeen.After(seen[o.UserID]) {
			seen[o.UserID] = o.LastSeen
		}
	}
	ids := make([]string, 0, len(seen))
	for id := range seen {
		ids = append(ids, id)
	}
	people, err := s.people(ctx, ids)
	if err != nil {
		return nil, err
	}
	for i := range people {
		people[i].LastSeen = seen[people[i].ID]
	}
	slices.SortFunc(people, func(a, b Linked) int { return b.LastSeen.Compare(a.LastSeen) })
	return people, nil
}

func days(d time.Duration) int { return int(d.Hours() / 24) }
