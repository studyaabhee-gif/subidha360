package user

import (
	"context"
	"errors"
	"fmt"
	"time"

	"go.mongodb.org/mongo-driver/v2/bson"
	"go.mongodb.org/mongo-driver/v2/mongo"

	"subidha360/backend/internal/apperr"
)

// Sign-in providers besides the phone.
const (
	SocialGoogle = "google"
	SocialApple  = "apple"
)

// SocialLogin is a Google or Apple account linked to a user.
type SocialLogin struct {
	// Key is provider:subject, the provider's own ID for the person. It is
	// unique across users.
	Key      string    `bson:"key" json:"-"`
	Provider string    `bson:"provider" json:"provider"`
	Email    string    `bson:"email,omitempty" json:"email,omitempty"`
	LinkedAt time.Time `bson:"linked_at" json:"linked_at"`
}

// SocialKey names one person at one provider.
func SocialKey(provider, subject string) string { return provider + ":" + subject }

// FindBySocial returns the user a Google or Apple account signs in to, or nil.
func (r *Repo) FindBySocial(ctx context.Context, key string) (*User, error) {
	var u User
	err := r.users.FindOne(ctx, bson.M{"social_logins.key": key}).Decode(&u)
	if errors.Is(err, mongo.ErrNoDocuments) {
		return nil, nil
	}
	if err != nil {
		return nil, fmt.Errorf("find social login: %w", err)
	}
	return &u, nil
}

// LinkSocial makes a Google or Apple account sign in to user id, replacing
// any earlier account from the same provider.
func (r *Repo) LinkSocial(ctx context.Context, id string, l SocialLogin) error {
	_, err := r.users.UpdateOne(ctx, bson.M{"_id": id}, bson.A{
		bson.M{"$set": bson.M{"social_logins": bson.M{"$concatArrays": bson.A{
			bson.M{"$filter": bson.M{
				"input": bson.M{"$ifNull": bson.A{"$social_logins", bson.A{}}},
				"cond":  bson.M{"$ne": bson.A{"$$this.provider", l.Provider}},
			}},
			bson.A{l},
		}}}},
	})
	if mongo.IsDuplicateKeyError(err) {
		return apperr.Conflict("already_linked", "that account already signs in to another phone number")
	}
	if err != nil {
		return fmt.Errorf("link social login: %w", err)
	}
	return nil
}

// UnlinkSocial stops a provider's account signing in to user id.
func (r *Repo) UnlinkSocial(ctx context.Context, id, provider string) error {
	res, err := r.users.UpdateOne(ctx, bson.M{"_id": id, "social_logins.provider": provider},
		bson.M{"$pull": bson.M{"social_logins": bson.M{"provider": provider}}})
	if err != nil {
		return fmt.Errorf("unlink social login: %w", err)
	}
	if res.MatchedCount == 0 {
		return apperr.NotFound("not_linked", "no such account is linked")
	}
	return nil
}
