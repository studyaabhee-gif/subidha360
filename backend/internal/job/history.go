package job

import (
	"context"
	"fmt"
	"net/http"
	"time"

	"go.mongodb.org/mongo-driver/v2/bson"

	"subidha360/backend/internal/auth"
	"subidha360/backend/internal/platform/httpx"
)

// PastWork is what a customer has had done by one provider, so a saved
// provider can be booked again for the same thing.
type PastWork struct {
	ProviderID string `bson:"_id" json:"provider_id"`
	// LastJobID is the most recent finished job, to copy when booking again.
	LastJobID   string    `bson:"last_job_id" json:"last_job_id"`
	CategoryID  int       `bson:"category_id" json:"category_id"`
	ServiceID   string    `bson:"service_id,omitempty" json:"service_id,omitempty"`
	CompletedAt time.Time `bson:"completed_at" json:"completed_at"`
	Jobs        int       `bson:"jobs" json:"jobs"`
}

// maxPastWork bounds the answer: no one has finished jobs with more
// providers than this worth showing.
const maxPastWork = 200

// PastWorkBySeeker lists, per provider, the customer's finished jobs with
// them, most recent provider first.
func (s *Service) PastWorkBySeeker(ctx context.Context, seekerID string) ([]PastWork, error) {
	cur, err := s.jobs.Aggregate(ctx, bson.A{
		bson.M{"$match": bson.M{
			"seeker_id": seekerID, "status": StatusCompleted,
			"provider_id": bson.M{"$exists": true, "$ne": ""},
		}},
		bson.M{"$sort": bson.M{"completed_at": -1}},
		bson.M{"$group": bson.M{
			"_id":          "$provider_id",
			"last_job_id":  bson.M{"$first": "$_id"},
			"category_id":  bson.M{"$first": "$category_id"},
			"service_id":   bson.M{"$first": "$service_id"},
			"completed_at": bson.M{"$first": "$completed_at"},
			"jobs":         bson.M{"$sum": 1},
		}},
		bson.M{"$sort": bson.M{"completed_at": -1}},
		bson.M{"$limit": maxPastWork},
	})
	if err != nil {
		return nil, fmt.Errorf("past work: %w", err)
	}
	rows := []PastWork{}
	if err := cur.All(ctx, &rows); err != nil {
		return nil, fmt.Errorf("read past work: %w", err)
	}
	return rows, nil
}

func (s *Service) handlePastWork(w http.ResponseWriter, r *http.Request) {
	rows, err := s.PastWorkBySeeker(r.Context(), auth.UserID(r.Context()))
	if err != nil {
		httpx.Error(w, err)
		return
	}
	httpx.JSON(w, http.StatusOK, rows)
}
