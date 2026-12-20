package provider

import (
	"context"
	"errors"
	"fmt"
	"log/slog"
	"time"

	"github.com/google/uuid"
	"go.mongodb.org/mongo-driver/v2/bson"

	"subidha360/backend/internal/notify"
	"subidha360/backend/internal/platform/mongodb"
	"subidha360/backend/internal/user"
)

const (
	// SelfieEvery is the shortest wait between selfie checks. A random extra
	// of up to selfieJitter is added, so nobody knows when the next one comes.
	SelfieEvery  = 90 * 24 * time.Hour
	selfieJitter = 30 * 24 * time.Hour
	// SelfieGrace is how long a provider has to send the selfie before the
	// badge is paused, and selfieRemind how long before that they are reminded.
	SelfieGrace  = 7 * 24 * time.Hour
	selfieRemind = 2 * 24 * time.Hour
	// policeRemind is how long before a police report runs out its owner is
	// told to renew it.
	policeRemind = 30 * 24 * time.Hour
	// sweepBatch caps each step of one sweep; the rest wait for the next.
	sweepBatch = 200
)

// Notification types for the checks, so the app can open the right screen.
const (
	NotePolice = "provider.police"
	NoteSelfie = "provider.selfie"
)

// NextSelfie is when to ask for the selfie after one taken at from.
func (s *Service) NextSelfie(from time.Time) time.Time {
	return from.Add(SelfieEvery + s.jitter(selfieJitter))
}

// SubmitSelfie stores the fresh selfie a provider was asked for and sends
// it to admins, who compare it with the card photo.
func (s *Service) SubmitSelfie(ctx context.Context, userID string, data []byte) error {
	fileType, err := checkFile(data, imageTypes)
	if err != nil {
		return err
	}
	d := &Document{ID: uuid.NewString(), UserID: userID, Kind: DocSelfieCheck, Type: fileType, Size: len(data), Data: data, CreatedAt: s.now()}
	if d.Data, err = s.docFiles.Keep(ctx, d.ID, fileType, data); err != nil {
		return err
	}
	err = mongodb.Tx(ctx, s.client, func(ctx context.Context) error {
		if _, err := s.providerFor(ctx, userID); err != nil {
			return err
		}
		if err := s.users.SubmitSelfie(ctx, userID, d.CreatedAt); err != nil {
			return err
		}
		// Only the latest is kept: the card selfie is the reference.
		if _, err := s.docs.DeleteMany(ctx, bson.M{"user_id": userID, "kind": DocSelfieCheck}); err != nil {
			return fmt.Errorf("replace selfie: %w", err)
		}
		if _, err := s.docs.InsertOne(ctx, d); err != nil {
			return fmt.Errorf("insert selfie: %w", err)
		}
		return nil
	})
	if err != nil {
		s.docFiles.Drop(ctx, d.ID)
	}
	return err
}

// RunChecks calls Sweep on an interval until ctx is cancelled.
func (s *Service) RunChecks(ctx context.Context, interval time.Duration) {
	ticker := time.NewTicker(interval)
	defer ticker.Stop()
	for {
		if err := s.Sweep(ctx, time.Now().UTC()); err != nil {
			slog.Error("provider checks", "err", err)
		}
		select {
		case <-ctx.Done():
			return
		case <-ticker.C:
		}
	}
}

// Sweep moves every check along: it plans and asks for selfies, reminds,
// pauses badges whose selfie is overdue, and warns about police reports
// that are running out or have run out.
func (s *Service) Sweep(ctx context.Context, now time.Time) error {
	if err := s.schedule(ctx, now); err != nil {
		return err
	}
	remindBy := now.Add(selfieRemind)
	steps := []struct {
		filter bson.M
		update bson.M
		note   func(*user.User) notify.Message
	}{
		{
			filter: bson.M{"is_verified": true, "selfie_check.status": bson.M{"$in": bson.A{nil, ""}}, "selfie_check.next_at": bson.M{"$lte": now}},
			update: bson.M{"$set": bson.M{"selfie_check.status": user.SelfieAsked, "selfie_check.asked_at": now, "selfie_check.due_by": now.Add(SelfieGrace), "selfie_check.reminded": false}},
			note: func(u *user.User) notify.Message {
				return notify.Message{UserID: u.ID, Type: NoteSelfie, Critical: true, Title: "Time for a quick selfie",
					Body: "To keep your Verified badge, take a selfie in the app within 7 days. It shows nobody else is using your account."}
			},
		},
		{
			filter: bson.M{"selfie_check.status": user.SelfieAsked, "selfie_check.reminded": bson.M{"$ne": true}, "selfie_check.due_by": bson.M{"$lte": remindBy, "$gt": now}},
			update: bson.M{"$set": bson.M{"selfie_check.reminded": true}},
			note: func(u *user.User) notify.Message {
				return notify.Message{UserID: u.ID, Type: NoteSelfie, Critical: true, Title: "2 days left for your selfie",
					Body: "Take the selfie we asked for in the app, or your Verified badge will be paused and you will stop getting new jobs."}
			},
		},
		{
			filter: bson.M{"selfie_check.status": user.SelfieAsked, "selfie_check.due_by": bson.M{"$lte": now}, "is_verified": true},
			update: bson.M{"$set": bson.M{"is_verified": false, "selfie_check.paused": true}},
			note: func(u *user.User) notify.Message {
				return notify.Message{UserID: u.ID, Type: NoteSelfie, Critical: true, Title: "Verified badge paused",
					Body: "We did not get your selfie in time, so you will not get new jobs until you send one. It takes a minute in the app."}
			},
		},
		{
			filter: bson.M{"police_check.valid_until": bson.M{"$gt": now, "$lte": now.Add(policeRemind)}, "police_check.reminded": bson.M{"$ne": true}},
			update: bson.M{"$set": bson.M{"police_check.reminded": true}},
			note: func(u *user.User) notify.Message {
				until := u.PoliceCheck.ValidUntil.In(nepal).Format("2 January 2006")
				return notify.Message{UserID: u.ID, Type: NotePolice, Title: "Renew your police report",
					Body: "Your police report is a year old on " + until + ". Get a new one from Nepal Police and upload it in the app to keep the Police checked badge."}
			},
		},
		{
			filter: bson.M{"police_check.valid_until": bson.M{"$lte": now}, "police_check.expiry_noted": bson.M{"$ne": true}},
			update: bson.M{"$set": bson.M{"police_check.expiry_noted": true, "police_check.reminded": true}},
			note: func(u *user.User) notify.Message {
				return notify.Message{UserID: u.ID, Type: NotePolice, Title: "Police checked badge removed",
					Body: "Your police report is now more than a year old. Upload a new one in the app to get the badge back."}
			},
		},
	}
	var errs []error
	for _, step := range steps {
		for range sweepBatch {
			var claimed *user.User
			err := mongodb.Tx(ctx, s.client, func(ctx context.Context) error {
				u, err := s.users.ClaimOne(ctx, step.filter, step.update)
				if err != nil || u == nil {
					claimed = nil
					return err
				}
				claimed = u
				return s.notify.Enqueue(ctx, step.note(u))
			})
			if err != nil {
				errs = append(errs, err)
				break
			}
			if claimed == nil {
				break
			}
		}
	}
	return errors.Join(errs...)
}

// schedule plans the first selfie check for verified providers who have
// none: about three months after their identity was approved, or within a
// month for anyone approved longer ago.
func (s *Service) schedule(ctx context.Context, now time.Time) error {
	rows, err := s.users.Unscheduled(ctx, sweepBatch)
	if err != nil {
		return err
	}
	for _, u := range rows {
		next := now.Add(s.jitter(selfieJitter))
		if v := u.Verification; v != nil && v.DecidedAt != nil && v.DecidedAt.Add(SelfieEvery).After(now) {
			next = s.NextSelfie(*v.DecidedAt)
		}
		if err := s.users.ScheduleSelfie(ctx, u.ID, next); err != nil {
			return err
		}
	}
	return nil
}
