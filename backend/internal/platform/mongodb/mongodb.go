// Package mongodb manages the MongoDB connection, transactions and indexes.
package mongodb

import (
	"context"
	"fmt"

	"go.mongodb.org/mongo-driver/v2/bson"
	"go.mongodb.org/mongo-driver/v2/mongo"
	"go.mongodb.org/mongo-driver/v2/mongo/options"
	"go.mongodb.org/mongo-driver/v2/mongo/writeconcern"
)

// Collection names.
const (
	Users          = "users"
	Jobs           = "jobs"
	Bids           = "bids"
	WalletAccounts = "wallet_accounts"
	WalletLedger   = "wallet_ledger"
	Notifications  = "notifications"
	Devices        = "devices"
	Reviews        = "reviews"
	Messages       = "messages"
	JobPhotos      = "job_photos"
	// JobVideos is a file store (GridFS) for clips of the problem, which are
	// too large for one document.
	JobVideos = "job_videos"
	// ProviderDocuments holds identity documents. Only the owner and admins
	// may read them.
	ProviderDocuments = "provider_documents"
	// ProviderPhotos is each provider's public gallery of past work.
	ProviderPhotos = "provider_photos"
	// Withdrawals are requests to move wallet money to a bank or eWallet.
	Withdrawals = "withdrawals"
	// Catalog is one document: the service list and site settings.
	Catalog         = "catalog"
	SupportThreads  = "support_threads"
	SupportMessages = "support_messages"
	// Flags are reports and automatic warning signs about accounts.
	Flags = "flags"
	// DailyViews holds one counter per page per day, and nothing personal.
	DailyViews = "daily_views"
	// AdminActions is the audit log of everything admins change.
	AdminActions = "admin_actions"
	// Conversations are chats between a job's customer and one provider.
	Conversations = "conversations"
	// ChatAttachments hold photos and voice notes sent in chats.
	ChatAttachments = "chat_attachments"
	// TopUps are payments into wallets through eSewa or Khalti.
	TopUps = "top_ups"
	// CustomerRatings are what providers privately say about customers after
	// a job. Only admins read them.
	CustomerRatings = "customer_ratings"
	// RepeatPlans post a customer's regular job again on a schedule.
	RepeatPlans = "repeat_plans"
	// ProviderWatches are customers waiting to hear a saved provider is free.
	ProviderWatches = "provider_watches"
	// DeviceLogins record which accounts signed in on which app install, to
	// spot one phone running several accounts.
	DeviceLogins = "device_logins"
)

// Connect opens a client and verifies the server is reachable.
func Connect(ctx context.Context, uri string) (*mongo.Client, error) {
	client, err := mongo.Connect(options.Client().ApplyURI(uri).SetWriteConcern(writeconcern.Majority()))
	if err != nil {
		return nil, fmt.Errorf("connect: %w", err)
	}
	if err := client.Ping(ctx, nil); err != nil {
		return nil, fmt.Errorf("ping: %w", err)
	}
	return client, nil
}

// Tx runs fn in a transaction. If ctx already carries a session, fn joins that
// transaction, so services can compose. The driver may call fn more than once
// on transient errors, so fn must have no side effects outside the database.
// Transactions require a replica set.
func Tx(ctx context.Context, client *mongo.Client, fn func(ctx context.Context) error) error {
	if mongo.SessionFromContext(ctx) != nil {
		return fn(ctx)
	}
	session, err := client.StartSession()
	if err != nil {
		return fmt.Errorf("start session: %w", err)
	}
	defer session.EndSession(ctx)

	var after *[]func()
	_, err = session.WithTransaction(ctx, func(ctx context.Context) (any, error) {
		// A fresh list each attempt, so a retried attempt does not keep
		// what a failed one asked for.
		after = &[]func(){}
		return nil, fn(context.WithValue(ctx, afterCommitKey{}, after))
	})
	if err != nil {
		return err
	}
	for _, f := range *after {
		f()
	}
	return nil
}

type afterCommitKey struct{}

// AfterCommit runs f once the transaction ctx belongs to has been saved, or
// at once outside a transaction. It never runs if the transaction fails.
// Use it for telling people about a change, so they never look before the
// change is there.
func AfterCommit(ctx context.Context, f func()) {
	if after, ok := ctx.Value(afterCommitKey{}).(*[]func()); ok {
		*after = append(*after, f)
		return
	}
	f()
}

// filesInDatabase finds files whose contents are still in the database, for
// moving to a file store. Only those records are indexed, so the index stays
// small, and empty once everything is moved.
var filesInDatabase = mongo.IndexModel{
	Keys: bson.D{{Key: "created_at", Value: 1}},
	Options: options.Index().SetName("files_in_database").
		SetPartialFilterExpression(bson.M{"data": bson.M{"$exists": true}}),
}

// EnsureIndexes creates every index and, as a side effect, every collection.
// Collections must exist before the first transaction touches them.
func EnsureIndexes(ctx context.Context, db *mongo.Database) error {
	indexes := map[string][]mongo.IndexModel{
		Users: {
			{Keys: bson.D{{Key: "phone_number", Value: 1}}, Options: options.Index().SetUnique(true)},
			{Keys: bson.D{{Key: "verification.identity.number_key", Value: 1}}, Options: options.Index().SetSparse(true)},
			{Keys: bson.D{{Key: "created_at", Value: -1}}},
			{Keys: bson.D{{Key: "provider_profile.service_area", Value: "2dsphere"}}},
			{Keys: bson.D{{Key: "verification.status", Value: 1}}},
			{Keys: bson.D{{Key: "police_check.status", Value: 1}}, Options: options.Index().SetSparse(true)},
			{Keys: bson.D{{Key: "police_check.valid_until", Value: 1}}, Options: options.Index().SetSparse(true)},
			{Keys: bson.D{{Key: "selfie_check.status", Value: 1}, {Key: "selfie_check.next_at", Value: 1}}, Options: options.Index().SetSparse(true)},
			// A Google or Apple account signs in to one user only.
			{Keys: bson.D{{Key: "social_logins.key", Value: 1}}, Options: options.Index().SetUnique(true).
				SetPartialFilterExpression(bson.M{"social_logins.key": bson.M{"$exists": true}})},
		},
		Jobs: {
			{Keys: bson.D{{Key: "job_location", Value: "2dsphere"}}},
			{Keys: bson.D{{Key: "seeker_id", Value: 1}, {Key: "created_at", Value: -1}}},
			{Keys: bson.D{{Key: "status", Value: 1}, {Key: "window_ends_at", Value: 1}}},
			{Keys: bson.D{{Key: "eligible_provider_ids", Value: 1}, {Key: "status", Value: 1}}},
			{Keys: bson.D{{Key: "created_at", Value: -1}}},
			{Keys: bson.D{{Key: "provider_id", Value: 1}, {Key: "created_at", Value: -1}}},
			{Keys: bson.D{{Key: "status", Value: 1}, {Key: "created_at", Value: -1}}},
			// For the fraud sweep.
			{Keys: bson.D{{Key: "cancellation.at", Value: -1}}, Options: options.Index().SetSparse(true)},
			{Keys: bson.D{{Key: "dispute.at", Value: -1}}, Options: options.Index().SetSparse(true)},
			// For the file store sweep, which asks which clips are still used.
			{Keys: bson.D{{Key: "video_ids", Value: 1}}, Options: options.Index().SetSparse(true)},
		},
		Bids: {
			{Keys: bson.D{{Key: "job_id", Value: 1}, {Key: "provider_id", Value: 1}}, Options: options.Index().SetUnique(true)},
		},
		WalletLedger: {
			// Makes each posting idempotent: a group can only be written once.
			{Keys: bson.D{{Key: "group_key", Value: 1}, {Key: "leg", Value: 1}}, Options: options.Index().SetUnique(true)},
			{Keys: bson.D{{Key: "account_id", Value: 1}, {Key: "created_at", Value: -1}}},
			{Keys: bson.D{{Key: "reference_job_id", Value: 1}}},
			{Keys: bson.D{{Key: "created_at", Value: -1}}},
			{Keys: bson.D{{Key: "transaction_type", Value: 1}, {Key: "created_at", Value: -1}}},
		},
		Notifications: {
			{Keys: bson.D{{Key: "status", Value: 1}, {Key: "next_attempt_at", Value: 1}}},
			{Keys: bson.D{{Key: "user_id", Value: 1}, {Key: "created_at", Value: -1}}},
			{Keys: bson.D{{Key: "user_id", Value: 1}, {Key: "group_key", Value: 1}, {Key: "created_at", Value: -1}}},
		},
		Devices: {
			{Keys: bson.D{{Key: "user_id", Value: 1}}},
		},
		Reviews: {
			{Keys: bson.D{{Key: "provider_id", Value: 1}, {Key: "created_at", Value: -1}}},
		},
		ProviderDocuments: {
			{Keys: bson.D{{Key: "user_id", Value: 1}, {Key: "kind", Value: 1}}},
			filesInDatabase,
		},
		ProviderPhotos: {
			{Keys: bson.D{{Key: "user_id", Value: 1}, {Key: "created_at", Value: -1}}},
			filesInDatabase,
		},
		Withdrawals: {
			// One waiting request per person keeps the books simple to follow.
			{Keys: bson.D{{Key: "user_id", Value: 1}}, Options: options.Index().SetUnique(true).SetPartialFilterExpression(bson.M{"status": "PENDING"})},
			{Keys: bson.D{{Key: "status", Value: 1}, {Key: "created_at", Value: -1}}},
			{Keys: bson.D{{Key: "user_id", Value: 1}, {Key: "created_at", Value: -1}}},
		},
		SupportThreads: {
			{Keys: bson.D{{Key: "user_id", Value: 1}, {Key: "last_message_at", Value: -1}}},
			{Keys: bson.D{{Key: "status", Value: 1}, {Key: "last_message_at", Value: -1}}},
		},
		SupportMessages: {
			{Keys: bson.D{{Key: "thread_id", Value: 1}, {Key: "created_at", Value: 1}}},
		},
		DailyViews: {
			{Keys: bson.D{{Key: "day", Value: 1}}},
		},
		Flags: {
			{Keys: bson.D{{Key: "dedupe_key", Value: 1}}, Options: options.Index().SetUnique(true)},
			{Keys: bson.D{{Key: "status", Value: 1}, {Key: "created_at", Value: -1}}},
			{Keys: bson.D{{Key: "reported_id", Value: 1}, {Key: "created_at", Value: -1}}},
		},
		AdminActions: {
			{Keys: bson.D{{Key: "at", Value: -1}}},
			{Keys: bson.D{{Key: "target_id", Value: 1}, {Key: "at", Value: -1}}},
		},
		Messages: {
			{Keys: bson.D{{Key: "job_id", Value: 1}, {Key: "created_at", Value: 1}}},
			{Keys: bson.D{{Key: "conv_id", Value: 1}, {Key: "created_at", Value: -1}, {Key: "_id", Value: -1}}},
			// A retried send with the same client ID is stored once.
			{Keys: bson.D{{Key: "conv_id", Value: 1}, {Key: "sender_id", Value: 1}, {Key: "client_id", Value: 1}}, Options: options.Index().SetUnique(true).SetPartialFilterExpression(bson.M{"client_id": bson.M{"$type": "string"}})},
		},
		Conversations: {
			{Keys: bson.D{{Key: "job_id", Value: 1}, {Key: "provider_id", Value: 1}}, Options: options.Index().SetUnique(true)},
			{Keys: bson.D{{Key: "seeker_id", Value: 1}, {Key: "last_message_at", Value: -1}}},
			{Keys: bson.D{{Key: "provider_id", Value: 1}, {Key: "last_message_at", Value: -1}}},
		},
		ChatAttachments: {
			{Keys: bson.D{{Key: "conv_id", Value: 1}}},
			filesInDatabase,
		},
		JobPhotos: {
			filesInDatabase,
		},
		TopUps: {
			{Keys: bson.D{{Key: "user_id", Value: 1}, {Key: "created_at", Value: -1}}},
		},
		CustomerRatings: {
			{Keys: bson.D{{Key: "seeker_id", Value: 1}, {Key: "created_at", Value: -1}}},
		},
		RepeatPlans: {
			{Keys: bson.D{{Key: "seeker_id", Value: 1}, {Key: "next_date", Value: 1}}},
			{Keys: bson.D{{Key: "paused", Value: 1}, {Key: "post_at", Value: 1}}},
			{Keys: bson.D{{Key: "source_job_id", Value: 1}}, Options: options.Index().SetUnique(true)},
		},
		ProviderWatches: {
			{Keys: bson.D{{Key: "provider_id", Value: 1}}},
			{Keys: bson.D{{Key: "seeker_id", Value: 1}}},
			{Keys: bson.D{{Key: "expires_at", Value: 1}}, Options: options.Index().SetExpireAfterSeconds(0)},
		},
		DeviceLogins: {
			{Keys: bson.D{{Key: "device_id", Value: 1}, {Key: "user_id", Value: 1}}, Options: options.Index().SetUnique(true)},
			{Keys: bson.D{{Key: "user_id", Value: 1}}},
			// Forgotten six months after the last sign-in.
			{Keys: bson.D{{Key: "last_seen", Value: 1}}, Options: options.Index().SetExpireAfterSeconds(180 * 24 * 3600)},
		},
	}
	for name, models := range indexes {
		if _, err := db.Collection(name).Indexes().CreateMany(ctx, models); err != nil {
			return fmt.Errorf("indexes for %s: %w", name, err)
		}
	}

	// wallet_accounts only uses _id, so it has no index to create it implicitly.
	names, err := db.ListCollectionNames(ctx, bson.M{"name": WalletAccounts})
	if err != nil {
		return fmt.Errorf("list collections: %w", err)
	}
	if len(names) == 0 {
		if err := db.CreateCollection(ctx, WalletAccounts); err != nil {
			return fmt.Errorf("create %s: %w", WalletAccounts, err)
		}
	}
	return nil
}
