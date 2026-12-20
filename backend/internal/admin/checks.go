package admin

import (
	"context"
	"net/http"
	"time"

	"subidha360/backend/internal/apperr"
	"subidha360/backend/internal/auth"
	"subidha360/backend/internal/notify"
	"subidha360/backend/internal/platform/httpx"
	"subidha360/backend/internal/platform/mongodb"
	"subidha360/backend/internal/provider"
)

const (
	ActionApprovePolice = "provider.police_approve"
	ActionRejectPolice  = "provider.police_reject"
	ActionApproveSelfie = "provider.selfie_approve"
	ActionRejectSelfie  = "provider.selfie_reject"
)

// policeValidityYears is how long a police clearance report counts, from the
// date printed on it.
const policeValidityYears = 1

// DecidePolice approves a provider's police clearance report with the date
// printed on it, or refuses it with a reason they will see. The Police
// checked badge lasts a year from that date.
func (s *Service) DecidePolice(ctx context.Context, adminID, userID string, approve bool, issuedOn, reason string) error {
	var validUntil time.Time
	if approve {
		issued, err := time.ParseInLocation("2006-01-02", issuedOn, nepal)
		if err != nil {
			return apperr.BadRequest("invalid_issued_on", "enter the date printed on the report, like 2026-03-15")
		}
		now := s.now()
		if issued.After(now) {
			return apperr.BadRequest("invalid_issued_on", "the report date cannot be in the future")
		}
		validUntil = issued.AddDate(policeValidityYears, 0, 0).UTC()
		if !validUntil.After(now) {
			return apperr.BadRequest("report_too_old", "this report is more than a year old; refuse it and ask for a new one")
		}
		reason = ""
	} else {
		var err error
		if reason, err = cleanReason(reason); err != nil {
			return err
		}
	}
	return mongodb.Tx(ctx, s.client, func(ctx context.Context) error {
		if err := s.userRepo.DecidePolice(ctx, userID, approve, issuedOn, validUntil, reason, adminID, s.now()); err != nil {
			return err
		}
		msg := notify.Message{UserID: userID, Type: provider.NotePolice}
		action, note := ActionApprovePolice, "issued "+issuedOn
		if approve {
			msg.Title = "Police report approved"
			msg.Body = "Customers now see a Police checked badge on your profile and bids until " + validUntil.In(nepal).Format("2 January 2006") + "."
		} else {
			action, note = ActionRejectPolice, reason
			msg.Title = "Police report not accepted"
			msg.Body = reason + " Upload a new report in the app."
		}
		if err := s.notify.Enqueue(ctx, msg); err != nil {
			return err
		}
		return s.record(ctx, adminID, action, TargetUser, userID, note)
	})
}

// DecideSelfie approves a provider's fresh selfie, or refuses it. Refusal
// pauses the Verified badge until a new selfie passes.
func (s *Service) DecideSelfie(ctx context.Context, adminID, userID string, approve bool, reason string) error {
	if approve {
		reason = ""
	} else {
		var err error
		if reason, err = cleanReason(reason); err != nil {
			return err
		}
	}
	now := s.now()
	return mongodb.Tx(ctx, s.client, func(ctx context.Context) error {
		if err := s.userRepo.DecideSelfie(ctx, userID, approve, reason, adminID, now, s.provider.NextSelfie(now)); err != nil {
			return err
		}
		msg := notify.Message{UserID: userID, Type: provider.NoteSelfie, Critical: !approve}
		action := ActionApproveSelfie
		if approve {
			msg.Title = "Selfie confirmed"
			msg.Body = "Thanks. Your Verified badge stays on and you keep getting jobs."
		} else {
			action = ActionRejectSelfie
			msg.Title = "Selfie not accepted"
			msg.Body = reason + " Your Verified badge is paused until a new selfie passes. Take one in the app."
		}
		if err := s.notify.Enqueue(ctx, msg); err != nil {
			return err
		}
		return s.record(ctx, adminID, action, TargetUser, userID, reason)
	})
}

func (s *Service) checkRoutes(mux *http.ServeMux, a *auth.Service) {
	mux.Handle("POST /v1/admin/users/{id}/police-check", a.RequireAdmin(s.handleDecidePolice))
	mux.Handle("POST /v1/admin/users/{id}/selfie-check", a.RequireAdmin(s.handleDecideSelfie))
}

func (s *Service) handleDecidePolice(w http.ResponseWriter, r *http.Request) {
	var req struct {
		Approve  bool   `json:"approve"`
		IssuedOn string `json:"issued_on"`
		Reason   string `json:"reason"`
	}
	if err := httpx.Decode(w, r, &req); err != nil {
		httpx.Error(w, err)
		return
	}
	if err := s.DecidePolice(r.Context(), auth.UserID(r.Context()), r.PathValue("id"), req.Approve, req.IssuedOn, req.Reason); err != nil {
		httpx.Error(w, err)
		return
	}
	s.handleUser(w, r)
}

func (s *Service) handleDecideSelfie(w http.ResponseWriter, r *http.Request) {
	var req struct {
		Approve bool   `json:"approve"`
		Reason  string `json:"reason"`
	}
	if err := httpx.Decode(w, r, &req); err != nil {
		httpx.Error(w, err)
		return
	}
	if err := s.DecideSelfie(r.Context(), auth.UserID(r.Context()), r.PathValue("id"), req.Approve, req.Reason); err != nil {
		httpx.Error(w, err)
		return
	}
	s.handleUser(w, r)
}
