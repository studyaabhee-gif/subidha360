package mongodb

import (
	"context"
	"errors"
	"os"
	"testing"
	"time"

	"github.com/google/uuid"
	"go.mongodb.org/mongo-driver/v2/bson"
)

func TestAfterCommitOutsideATransactionRunsAtOnce(t *testing.T) {
	ran := false
	AfterCommit(context.Background(), func() { ran = true })
	if !ran {
		t.Fatal("did not run")
	}
}

func TestAfterCommitWaitsForTheTransaction(t *testing.T) {
	uri := os.Getenv("TEST_MONGO_URI")
	if uri == "" {
		t.Skip("TEST_MONGO_URI not set; needs a MongoDB replica set")
	}
	ctx, cancel := context.WithTimeout(context.Background(), 60*time.Second)
	defer cancel()
	client, err := Connect(ctx, uri)
	if err != nil {
		t.Fatal(err)
	}
	defer client.Disconnect(context.Background())
	db := client.Database("test_" + uuid.NewString()[:8])
	defer db.Drop(context.Background())
	coll := db.Collection("things")
	if err := db.CreateCollection(ctx, "things"); err != nil {
		t.Fatal(err)
	}

	// Saved: runs after, and sees the change; nested Tx calls share the list.
	var seen int64 = -1
	err = Tx(ctx, client, func(ctx context.Context) error {
		if _, err := coll.InsertOne(ctx, bson.M{"_id": "a"}); err != nil {
			return err
		}
		return Tx(ctx, client, func(ctx context.Context) error {
			AfterCommit(ctx, func() {
				seen, _ = coll.CountDocuments(context.Background(), bson.M{"_id": "a"})
			})
			if seen != -1 {
				t.Error("ran before the transaction was saved")
			}
			return nil
		})
	})
	if err != nil {
		t.Fatal(err)
	}
	if seen != 1 {
		t.Fatalf("after commit saw %d documents, want 1", seen)
	}

	// Failed: never runs.
	ran := false
	err = Tx(ctx, client, func(ctx context.Context) error {
		AfterCommit(ctx, func() { ran = true })
		return errors.New("no")
	})
	if err == nil || ran {
		t.Fatalf("failed transaction: err %v, ran %v", err, ran)
	}
}
