package user

import (
	"context"
	"errors"
	"fmt"
	"time"

	"go.mongodb.org/mongo-driver/v2/bson"
	"go.mongodb.org/mongo-driver/v2/mongo"
	"go.mongodb.org/mongo-driver/v2/mongo/options"

	"subidha360/backend/internal/apperr"
)

// SelfieAsked means a verified provider has been asked for a fresh selfie
// and has not sent it yet. A selfie check is otherwise empty (nothing
// asked), CheckPending (sent, waiting for an admin) or CheckRejected.
const SelfieAsked = "ASKED"

// PoliceCheck is a provider's police clearance report and what an admin
// decided about it. A new report waits as PENDING while an earlier approval
// stays in force until ValidUntil, so renewing never drops the badge early.
type PoliceCheck struct {
	// Status is PENDING, APPROVED or REJECTED for the latest report.
	Status      string     `bson:"status" json:"status"`
	SubmittedAt time.Time  `bson:"submitted_at" json:"submitted_at"`
	DecidedAt   *time.Time `bson:"decided_at,omitempty" json:"decided_at,omitempty"`
	DecidedBy   string     `bson:"decided_by,omitempty" json:"-"`
	// Reason is shown to the provider when a report is refused.
	Reason string `bson:"reason,omitempty" json:"reason,omitempty"`
	// IssuedOn is the date printed on the last approved report, YYYY-MM-DD.
	IssuedOn string `bson:"issued_on,omitempty" json:"issued_on,omitempty"`
	// ValidUntil is a year after IssuedOn. The badge shows until then.
	ValidUntil *time.Time `bson:"valid_until,omitempty" json:"valid_until,omitempty"`
	// Reminded and ExpiryNoted stop the renewal messages repeating.
	Reminded    bool `bson:"reminded,omitempty" json:"-"`
	ExpiryNoted bool `bson:"expiry_noted,omitempty" json:"-"`
}

// SelfieCheck is the occasional fresh selfie asked of verified providers.
type SelfieCheck struct {
	// Status is empty, SelfieAsked, CheckPending or CheckRejected.
	Status string `bson:"status,omitempty" json:"status"`
	// NextAt is when the next selfie will be asked for. It is never sent to
	// the provider, so the request cannot be planned around.
	NextAt      time.Time  `bson:"next_at" json:"-"`
	AskedAt     *time.Time `bson:"asked_at,omitempty" json:"asked_at,omitempty"`
	DueBy       *time.Time `bson:"due_by,omitempty" json:"due_by,omitempty"`
	SubmittedAt *time.Time `bson:"submitted_at,omitempty" json:"submitted_at,omitempty"`
	// Reason is shown to the provider when a selfie is refused.
	Reason       string     `bson:"reason,omitempty" json:"reason,omitempty"`
	LastPassedAt *time.Time `bson:"last_passed_at,omitempty" json:"last_passed_at,omitempty"`
	DecidedBy    string     `bson:"decided_by,omitempty" json:"-"`
	Reminded     bool       `bson:"reminded,omitempty" json:"-"`
	// Paused means this check took the Verified badge away, so passing it
	// gives the badge back.
	Paused bool `bson:"paused,omitempty" json:"paused,omitempty"`
}

// PoliceValid reports whether an approved police report is under a year old.
func (u *User) PoliceValid(now time.Time) bool {
	return u.PoliceCheck != nil && u.PoliceCheck.ValidUntil != nil && u.PoliceCheck.ValidUntil.After(now)
}

// SelfiePaused reports whether the badge is off only because a selfie
// re-check is overdue or was refused.
func (u *User) SelfiePaused() bool {
	return !u.IsVerified && u.SelfieCheck != nil && u.SelfieCheck.Paused
}

// SubmitPolice marks a newly uploaded police report as waiting for an admin.
func (r *Repo) SubmitPolice(ctx context.Context, id string, at time.Time) error {
	_, err := r.users.UpdateOne(ctx, bson.M{"_id": id}, bson.M{
		"$set":   bson.M{"police_check.status": CheckPending, "police_check.submitted_at": at},
		"$unset": bson.M{"police_check.reason": "", "police_check.decided_at": "", "police_check.decided_by": ""},
	})
	if err != nil {
		return fmt.Errorf("submit police report: %w", err)
	}
	return nil
}

// ClearPolice forgets the police check when its report is deleted, so the
// badge cannot outlive the document behind it.
func (r *Repo) ClearPolice(ctx context.Context, id string) error {
	if _, err := r.users.UpdateOne(ctx, bson.M{"_id": id}, bson.M{"$unset": bson.M{"police_check": ""}}); err != nil {
		return fmt.Errorf("clear police check: %w", err)
	}
	return nil
}

// DecidePolice records an admin's decision on a waiting police report.
// Approval starts a new year of the badge; refusal leaves an earlier,
// still valid approval in place.
func (r *Repo) DecidePolice(ctx context.Context, id string, approved bool, issuedOn string, validUntil time.Time, reason, by string, at time.Time) error {
	set := bson.M{"police_check.decided_at": at, "police_check.decided_by": by}
	unset := bson.M{}
	if approved {
		set["police_check.status"] = CheckApproved
		set["police_check.issued_on"] = issuedOn
		set["police_check.valid_until"] = validUntil
		unset["police_check.reason"] = ""
		unset["police_check.reminded"] = ""
		unset["police_check.expiry_noted"] = ""
	} else {
		set["police_check.status"] = CheckRejected
		set["police_check.reason"] = reason
	}
	res, err := r.users.UpdateOne(ctx, bson.M{"_id": id, "police_check.status": CheckPending}, bson.M{"$set": set, "$unset": unset})
	if err != nil {
		return fmt.Errorf("decide police report: %w", err)
	}
	if res.MatchedCount == 0 {
		return apperr.Conflict("no_report_waiting", "this provider has no police report waiting")
	}
	return nil
}

// Unscheduled lists verified providers with no selfie check planned yet.
func (r *Repo) Unscheduled(ctx context.Context, limit int64) ([]User, error) {
	cur, err := r.users.Find(ctx, bson.M{"is_verified": true, "selfie_check": bson.M{"$exists": false}},
		options.Find().SetLimit(limit).SetProjection(bson.M{"_id": 1, "verification.decided_at": 1}))
	if err != nil {
		return nil, fmt.Errorf("find unscheduled: %w", err)
	}
	rows := []User{}
	if err := cur.All(ctx, &rows); err != nil {
		return nil, fmt.Errorf("read unscheduled: %w", err)
	}
	return rows, nil
}

// ScheduleSelfie plans the first selfie check of someone who has none.
func (r *Repo) ScheduleSelfie(ctx context.Context, id string, next time.Time) error {
	_, err := r.users.UpdateOne(ctx, bson.M{"_id": id, "selfie_check": bson.M{"$exists": false}},
		bson.M{"$set": bson.M{"selfie_check": SelfieCheck{NextAt: next}}})
	if err != nil {
		return fmt.Errorf("schedule selfie: %w", err)
	}
	return nil
}

// ClaimOne applies update to one user matching filter and returns that user
// as it was before. It returns nil when nobody matches. The update must take
// the user out of the filter, so repeated calls work through a queue.
func (r *Repo) ClaimOne(ctx context.Context, filter, update bson.M) (*User, error) {
	var u User
	err := r.users.FindOneAndUpdate(ctx, filter, update).Decode(&u)
	if errors.Is(err, mongo.ErrNoDocuments) {
		return nil, nil
	}
	if err != nil {
		return nil, fmt.Errorf("claim user: %w", err)
	}
	return &u, nil
}

// SubmitSelfie marks a fresh selfie as waiting for an admin. It is only
// taken when one was asked for or the last one was refused.
func (r *Repo) SubmitSelfie(ctx context.Context, id string, at time.Time) error {
	res, err := r.users.UpdateOne(ctx,
		bson.M{"_id": id, "selfie_check.status": bson.M{"$in": bson.A{SelfieAsked, CheckRejected}}},
		bson.M{"$set": bson.M{"selfie_check.status": CheckPending, "selfie_check.submitted_at": at}, "$unset": bson.M{"selfie_check.reason": ""}},
	)
	if err != nil {
		return fmt.Errorf("submit selfie: %w", err)
	}
	if res.MatchedCount == 0 {
		return apperr.Conflict("selfie_not_needed", "we have not asked you for a selfie")
	}
	return nil
}

// DecideSelfie records an admin's decision on a waiting selfie. Approval
// plans the next one and gives back a badge this check paused. Refusal
// pauses the badge until a new selfie passes, because a different face may
// mean someone else is using the account.
func (r *Repo) DecideSelfie(ctx context.Context, id string, approved bool, reason, by string, at, next time.Time) error {
	u, err := r.Get(ctx, id)
	if err != nil {
		return err
	}
	c := u.SelfieCheck
	if c == nil || c.Status != CheckPending {
		return apperr.Conflict("no_selfie_waiting", "this provider has no selfie waiting")
	}
	var update bson.M
	if approved {
		set := bson.M{"selfie_check": SelfieCheck{NextAt: next, LastPassedAt: &at, DecidedBy: by}}
		if c.Paused && u.Verification != nil && u.Verification.Status == CheckApproved {
			set["is_verified"] = true
		}
		update = bson.M{"$set": set}
	} else {
		update = bson.M{"$set": bson.M{
			"selfie_check.status": CheckRejected, "selfie_check.reason": reason, "selfie_check.decided_by": by,
			"selfie_check.paused": true, "is_verified": false,
		}}
	}
	res, err := r.users.UpdateOne(ctx, bson.M{"_id": id, "selfie_check.status": CheckPending}, update)
	if err != nil {
		return fmt.Errorf("decide selfie: %w", err)
	}
	if res.MatchedCount == 0 {
		return apperr.Conflict("no_selfie_waiting", "this provider has no selfie waiting")
	}
	return nil
}
