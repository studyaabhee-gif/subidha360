package safety

import (
	"context"
	"fmt"
	"log/slog"
	"net/http"
	"regexp"
	"strings"
	"time"
	"unicode/utf8"

	"github.com/google/uuid"
	"go.mongodb.org/mongo-driver/v2/mongo"

	"subidha360/backend/internal/apperr"
	"subidha360/backend/internal/auth"
	"subidha360/backend/internal/job"
	"subidha360/backend/internal/platform/httpx"
	"subidha360/backend/internal/realtime"
	"subidha360/backend/internal/user"
)

// ReasonSOS marks a flag raised by someone asking for help during a job.
const ReasonSOS = "sos"

// sosRepeat is how long a second press of SOS for the same job counts as
// the same alert, so a panicked double tap does not text the contact twice.
const sosRepeat = 2 * time.Minute

var nepalMobile = regexp.MustCompile(`^\+9779\d{9}$`)

// SMSSender sends a text message.
type SMSSender interface {
	Send(ctx context.Context, phone, message string) error
}

// Publisher sends live events to apps, here to admins.
type Publisher interface {
	Publish(ctx context.Context, ev realtime.Event, to ...string)
}

// EnableSOS gives the service what an alert needs: who to text, how, and
// how to reach the team at once.
func (s *Service) EnableSOS(users *user.Repo, sms SMSSender, live Publisher) {
	s.users, s.sms, s.live = users, sms, live
}

// SOSPoint is where the person was when they pressed SOS, if the phone knew.
type SOSPoint struct {
	Lat float64 `json:"lat"`
	Lng float64 `json:"lng"`
}

// SOSResult tells the app who was alerted.
type SOSResult struct {
	TeamAlerted     bool   `json:"team_alerted"`
	ContactAlerted  bool   `json:"contact_alerted"`
	ContactName     string `json:"contact_name,omitempty"`
	AlreadyReceived bool   `json:"already_received,omitempty"`
}

// SOS raises an urgent alert from either side of a booked or running job:
// the team sees it at once, and the person's emergency contact gets a text
// with the job and the other person's details.
func (s *Service) SOS(ctx context.Context, userID, jobID string, at *SOSPoint) (*SOSResult, error) {
	j, err := s.jobs.Party(ctx, userID, jobID)
	if err != nil {
		return nil, err
	}
	switch j.Status {
	case job.StatusAccepted, job.StatusInProgress, job.StatusDisputed:
	default:
		return nil, apperr.Conflict("sos_not_active",
			"SOS is for jobs that are booked or under way. In an emergency, call the police on 100")
	}
	if at != nil && (at.Lat < -90 || at.Lat > 90 || at.Lng < -180 || at.Lng > 180) {
		at = nil
	}
	other, role, otherRole := j.ProviderID, "customer", "provider"
	if userID == j.ProviderID {
		other, role, otherRole = j.SeekerID, "provider", "customer"
	}
	me, err := s.users.Get(ctx, userID)
	if err != nil {
		return nil, err
	}
	names, err := s.users.Names(ctx, []string{other})
	if err != nil {
		return nil, err
	}

	lat, lng := j.JobLocation.Coordinates[1], j.JobLocation.Coordinates[0]
	where := "job address"
	if at != nil {
		lat, lng, where = at.Lat, at.Lng, "their phone"
	}
	mapLink := fmt.Sprintf("https://maps.google.com/?q=%.5f,%.5f", lat, lng)
	details := fmt.Sprintf("SOS from the %s. Address: %s. Location (%s): %s. Other person: %s %s.",
		role, j.Address, where, mapLink, otherRole, nameOr(names[other], "not named"))
	if utf8.RuneCountInString(details) > 2*maxDetails {
		details = string([]rune(details)[:2*maxDetails])
	}

	now := s.now()
	f := Flag{
		ID: uuid.NewString(), ReporterID: userID, ReportedID: other, JobID: jobID,
		Reason: ReasonSOS, Details: details, Status: StatusOpen, CreatedAt: now,
		DedupeKey: fmt.Sprintf("sos:%s:%s:%d", jobID, userID, now.Unix()/int64(sosRepeat.Seconds())),
	}
	if _, err := s.flags.InsertOne(ctx, f); mongo.IsDuplicateKeyError(err) {
		return &SOSResult{TeamAlerted: true, AlreadyReceived: true}, nil
	} else if err != nil {
		return nil, fmt.Errorf("save sos: %w", err)
	}
	slog.Warn("sos raised", "job", jobID, "flag", f.ID)
	s.live.Publish(ctx, realtime.Event{Type: "safety.sos", Data: map[string]any{
		"flag_id": f.ID, "job_id": jobID, "role": role,
	}}, realtime.Admins)

	res := &SOSResult{TeamAlerted: true}
	if c := me.EmergencyContact; c != nil {
		text := fmt.Sprintf("Subidha360 SOS: %s asked for help during a home-service job at %s. "+
			"The %s there is %s. Location: %s. Please check on them now.",
			nameOr(me.DisplayName, "Your contact"), j.Address, otherRole, nameOr(names[other], "not named"), mapLink)
		if err := s.sms.Send(ctx, c.Phone, text); err != nil {
			// The team already has the alert; a failed text must not hide that.
			slog.Error("sos text failed", "flag", f.ID, "err", err)
		} else {
			res.ContactAlerted, res.ContactName = true, c.Name
		}
	}
	return res, nil
}

func nameOr(name, fallback string) string {
	if strings.TrimSpace(name) == "" {
		return fallback
	}
	return name
}

func (s *Service) handleSOS(w http.ResponseWriter, r *http.Request) {
	var req struct {
		Lat *float64 `json:"lat"`
		Lng *float64 `json:"lng"`
	}
	if r.ContentLength != 0 {
		if err := httpx.Decode(w, r, &req); err != nil {
			httpx.Error(w, err)
			return
		}
	}
	var at *SOSPoint
	if req.Lat != nil && req.Lng != nil {
		at = &SOSPoint{Lat: *req.Lat, Lng: *req.Lng}
	}
	res, err := s.SOS(r.Context(), auth.UserID(r.Context()), r.PathValue("id"), at)
	if err != nil {
		httpx.Error(w, err)
		return
	}
	httpx.JSON(w, http.StatusOK, res)
}

func (s *Service) handleEmergencyContact(w http.ResponseWriter, r *http.Request) {
	var req user.EmergencyContact
	if err := httpx.Decode(w, r, &req); err != nil {
		httpx.Error(w, err)
		return
	}
	req.Name = strings.TrimSpace(req.Name)
	req.Phone = strings.ReplaceAll(strings.TrimSpace(req.Phone), " ", "")
	if len(req.Phone) == 10 && strings.HasPrefix(req.Phone, "9") {
		req.Phone = "+977" + req.Phone
	}
	if req.Name == "" || utf8.RuneCountInString(req.Name) > 60 {
		httpx.Error(w, apperr.BadRequest("invalid_name", "give the contact's name, up to 60 letters"))
		return
	}
	if !nepalMobile.MatchString(req.Phone) {
		httpx.Error(w, apperr.BadRequest("invalid_phone", "give a Nepal mobile number, like 98XXXXXXXX"))
		return
	}
	if err := s.users.SetEmergencyContact(r.Context(), auth.UserID(r.Context()), &req); err != nil {
		httpx.Error(w, err)
		return
	}
	httpx.JSON(w, http.StatusOK, req)
}

func (s *Service) handleRemoveEmergencyContact(w http.ResponseWriter, r *http.Request) {
	if err := s.users.SetEmergencyContact(r.Context(), auth.UserID(r.Context()), nil); err != nil {
		httpx.Error(w, err)
		return
	}
	w.WriteHeader(http.StatusNoContent)
}
