package app_test

import (
	"bytes"
	"context"
	"os"
	"path/filepath"
	"testing"
	"time"

	"go.mongodb.org/mongo-driver/v2/bson"
	"go.mongodb.org/mongo-driver/v2/mongo/options"

	"subidha360/backend/internal/app"
	"subidha360/backend/internal/platform/filestore"
	"subidha360/backend/internal/platform/mongodb"
)

func TestFilesMoveToTheStore(t *testing.T) {
	dir := t.TempDir()
	store, err := filestore.NewDir(dir)
	if err != nil {
		t.Fatal(err)
	}
	h := newHarness(t, func(d *app.Deps) { d.Files = store })
	ctx := context.Background()
	seeker := h.login()
	provider := h.provider(ktmLat, ktmLng, 5000, 1)
	jobID := h.createJob(seeker, ktmLat, ktmLng, 1)
	admin := h.admin()

	// Files uploaded before the store was set up: a photo kept in its record
	// and a clip kept in GridFS.
	oldPhoto, oldVideo := "old-photo", "old-video"
	if _, err := h.db.Collection(mongodb.JobPhotos).InsertOne(ctx, bson.M{
		"_id": oldPhoto, "job_id": jobID, "type": "image/png", "data": pngBytes, "created_at": time.Now().UTC(),
	}); err != nil {
		t.Fatal(err)
	}
	videos := h.db.GridFSBucket(options.GridFSBucket().SetName(mongodb.JobVideos))
	if err := videos.UploadFromStreamWithID(ctx, oldVideo, oldVideo, bytes.NewReader(mp4Bytes),
		options.GridFSUpload().SetMetadata(bson.M{"job_id": jobID, "type": "video/mp4"})); err != nil {
		t.Fatal(err)
	}
	if _, err := h.db.Collection(mongodb.Jobs).UpdateOne(ctx, bson.M{"_id": jobID}, bson.M{
		"$push": bson.M{"photo_ids": oldPhoto, "video_ids": oldVideo},
	}); err != nil {
		t.Fatal(err)
	}

	photos := "/v1/jobs/" + jobID + "/photos"
	play := func(videoID string) []byte {
		t.Helper()
		link := h.must(200, "GET", "/v1/jobs/"+jobID+"/videos/"+videoID+"/link", provider.access, nil)["url"].(string)
		status, body, headers := h.raw("GET", link, "", nil)
		if status != 200 || headers.Get("Content-Type") != "video/mp4" {
			t.Fatalf("play %s = %d %v", videoID, status, headers)
		}
		return body
	}
	photo := func(photoID string) []byte {
		t.Helper()
		status, body, _ := h.raw("GET", photos+"/"+photoID, provider.access, nil)
		if status != 200 {
			t.Fatalf("photo %s = %d", photoID, status)
		}
		return body
	}
	if !bytes.Equal(photo(oldPhoto), pngBytes) || !bytes.Equal(play(oldVideo), mp4Bytes) {
		t.Fatal("old files not served before moving")
	}

	// New uploads go straight to the store.
	status, body, _ := h.raw("POST", photos, seeker.access, pngBytes)
	if status != 201 {
		t.Fatalf("upload = %d: %s", status, body)
	}
	newPhoto := h.must(200, "GET", "/v1/jobs/"+jobID, seeker.access, nil)["photo_ids"].([]any)[1].(string)
	var rec bson.M
	if err := h.db.Collection(mongodb.JobPhotos).FindOne(ctx, bson.M{"_id": newPhoto}).Decode(&rec); err != nil {
		t.Fatal(err)
	}
	if _, ok := rec["data"]; ok {
		t.Fatal("new photo kept in the database")
	}
	if _, err := os.Stat(filepath.Join(dir, "job-photos", newPhoto)); err != nil {
		t.Fatalf("new photo not in the store: %v", err)
	}
	if !bytes.Equal(photo(newPhoto), pngBytes) {
		t.Fatal("new photo not served")
	}

	usage := h.must(200, "GET", "/v1/admin/storage", admin.access, nil)
	if usage["store"] == "" || usage["database_bytes"].(float64) <= 0 {
		t.Fatalf("usage = %v", usage)
	}
	waiting := func() float64 {
		n := 0.0
		for _, k := range h.must(200, "GET", "/v1/admin/storage", admin.access, nil)["in_database"].([]any) {
			n += k.(map[string]any)["files"].(float64)
		}
		return n
	}
	if n := waiting(); n != 2 {
		t.Fatalf("files waiting = %v, want 2", n)
	}

	moved, err := h.app.Storage.Move(ctx)
	if err != nil || moved != 2 {
		t.Fatalf("move = %d, %v", moved, err)
	}
	if n := waiting(); n != 0 {
		t.Fatalf("files waiting after move = %v", n)
	}
	if err := h.db.Collection(mongodb.JobPhotos).FindOne(ctx, bson.M{"_id": oldPhoto}).Decode(&rec); err != nil {
		t.Fatal(err)
	}
	if _, ok := rec["data"]; ok || rec["size"] != int32(len(pngBytes)) {
		t.Fatalf("moved record = %v", rec)
	}
	if !bytes.Equal(photo(oldPhoto), pngBytes) || !bytes.Equal(play(oldVideo), mp4Bytes) {
		t.Fatal("moved files not served")
	}
	if moved, err := h.app.Storage.Move(ctx); err != nil || moved != 0 {
		t.Fatalf("second move = %d, %v", moved, err)
	}

	// The sweep clears files whose record is gone, once they are old enough.
	h.must(204, "DELETE", photos+"/"+oldPhoto, seeker.access, nil)
	h.must(204, "DELETE", "/v1/jobs/"+jobID+"/videos/"+oldVideo, seeker.access, nil)
	if _, err := os.Stat(filepath.Join(dir, "job-videos", oldVideo)); !os.IsNotExist(err) {
		t.Fatalf("deleted video still stored: %v", err)
	}
	orphan := filepath.Join(dir, "job-photos", oldPhoto)
	if _, err := os.Stat(orphan); err != nil {
		t.Fatalf("expected the deleted photo to wait for the sweep: %v", err)
	}
	if err := h.app.Storage.Sweep(ctx, time.Now()); err != nil {
		t.Fatal(err)
	}
	if _, err := os.Stat(orphan); err != nil {
		t.Fatal("sweep removed a fresh file")
	}
	if err := h.app.Storage.Sweep(ctx, time.Now().Add(2*time.Hour)); err != nil {
		t.Fatal(err)
	}
	if _, err := os.Stat(orphan); !os.IsNotExist(err) {
		t.Fatalf("sweep kept an unused file: %v", err)
	}
	if !bytes.Equal(photo(newPhoto), pngBytes) {
		t.Fatal("sweep removed a file still in use")
	}
}

func TestStorageUsageWithoutStore(t *testing.T) {
	h := newHarness(t)
	admin := h.admin()
	u := h.must(200, "GET", "/v1/admin/storage", admin.access, nil)
	if u["store"] != "" || len(u["in_database"].([]any)) != 5 {
		t.Fatalf("usage = %v", u)
	}
}
