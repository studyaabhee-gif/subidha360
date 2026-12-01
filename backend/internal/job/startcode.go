package job

import (
	"context"
	"crypto/rand"
	"crypto/subtle"
	"fmt"
	"math/big"
	"net/http"
	"strings"
	"time"

	"go.mongodb.org/mongo-driver/v2/bson"

	"subidha360/backend/internal/apperr"
	"subidha360/backend/internal/auth"
	"subidha360/backend/internal/platform/httpx"
)

// startCodeTries is how many wrong codes a provider may enter before the
// customer has to make a new one, so a code cannot be guessed.
const startCodeTries = 5

var errNoStartCode = apperr.Conflict("no_start_code", "a start code is only used before work begins")

func newStartCode() (string, error) {
	n, err := rand.Int(rand.Reader, big.NewInt(10000))
	if err != nil {
		return "", fmt.Errorf("start code: %w", err)
	}
	return fmt.Sprintf("%04d", n.Int64()), nil
}

// StartCode returns the customer's door code for a hired job, making one the
// first time, or a fresh one when asked.
func (s *Service) StartCode(ctx context.Context, seekerID, id string, fresh bool) (string, error) {
	j, err := s.load(ctx, id)
	if err != nil {
		return "", err
	}
	if j.SeekerID != seekerID {
		return "", apperr.NotFound("job_not_found", "job not found")
	}
	if j.Status != StatusAccepted {
		return "", errNoStartCode
	}
	if j.StartCode != "" && !fresh {
		return j.StartCode, nil
	}
	code, err := newStartCode()
	if err != nil {
		return "", err
	}
	res, err := s.jobs.UpdateOne(ctx, bson.M{"_id": id, "status": StatusAccepted}, bson.M{
		"$set": bson.M{"start_code": code, "start_code_tries": 0, "updated_at": time.Now().UTC()},
	})
	if err != nil {
		return "", fmt.Errorf("save start code: %w", err)
	}
	if res.MatchedCount == 0 {
		return "", errNoStartCode
	}
	return code, nil
}

// checkStartCode makes sure the provider starting a job was given the
// customer's code. Anyone else gets the usual not-allowed answer from the
// state change.
func (s *Service) checkStartCode(ctx context.Context, providerID, id, code string) error {
	j, err := s.load(ctx, id)
	if err != nil || j.ProviderID != providerID || j.Status != StatusAccepted {
		return nil
	}
	if j.StartCode == "" {
		return apperr.Conflict("start_code_missing",
			"ask the customer to open this job in the app to see the start code")
	}
	if j.StartCodeTries >= startCodeTries {
		return apperr.TooManyRequests("start_code_locked",
			"too many wrong codes. Ask the customer to make a new start code in the app")
	}
	if subtle.ConstantTimeCompare([]byte(strings.TrimSpace(code)), []byte(j.StartCode)) == 1 {
		return nil
	}
	if _, err := s.jobs.UpdateOne(ctx, bson.M{"_id": id}, bson.M{"$inc": bson.M{"start_code_tries": 1}}); err != nil {
		return fmt.Errorf("count start code tries: %w", err)
	}
	return apperr.BadRequest("wrong_start_code",
		"that code is not right. Ask the customer for the 4-digit code in their app")
}

func (s *Service) handleStartCode(fresh bool) http.HandlerFunc {
	return func(w http.ResponseWriter, r *http.Request) {
		code, err := s.StartCode(r.Context(), auth.UserID(r.Context()), r.PathValue("id"), fresh)
		if err != nil {
			httpx.Error(w, err)
			return
		}
		httpx.JSON(w, http.StatusOK, map[string]any{"code": code, "tries_left": startCodeTries})
	}
}
