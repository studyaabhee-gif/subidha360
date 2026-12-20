// Package storage moves uploaded files out of the database into a file
// store, clears stored files nothing uses any more, and reports how full the
// database is.
package storage

import (
	"context"
	"errors"
	"fmt"
	"io"
	"log/slog"
	"time"

	"go.mongodb.org/mongo-driver/v2/bson"
	"go.mongodb.org/mongo-driver/v2/mongo"
	"go.mongodb.org/mongo-driver/v2/mongo/options"

	"subidha360/backend/internal/platform/filestore"
	"subidha360/backend/internal/platform/mongodb"
)

// sweepAfter is how old a stored file must be before the sweep may remove
// it. Uploads are stored a moment before their record is saved, so a fresh
// file without a record is normal.
const sweepAfter = time.Hour

// kind is one sort of file kept in a collection, one record per file.
type kind struct {
	name       string
	collection string
	prefix     string
}

var kinds = []kind{
	{"Job photos", mongodb.JobPhotos, filestore.PrefixJobPhotos},
	{"ID documents", mongodb.ProviderDocuments, filestore.PrefixDocuments},
	{"Gallery photos", mongodb.ProviderPhotos, filestore.PrefixGallery},
	{"Chat files", mongodb.ChatAttachments, filestore.PrefixChat},
}

const videosName = "Job videos"

type Service struct {
	db     *mongo.Database
	store  filestore.Store
	videos *mongo.GridFSBucket
	limit  int64
}

// NewService works with store, which may be nil: then files stay in the
// database and only Usage does anything. limit is the database size to warn
// about.
func NewService(db *mongo.Database, store filestore.Store, limit int64) *Service {
	return &Service{
		db: db, store: store, limit: limit,
		videos: db.GridFSBucket(options.GridFSBucket().SetName(mongodb.JobVideos)),
	}
}

// Run moves files and sweeps the store now and then on every interval,
// until ctx is cancelled.
func (s *Service) Run(ctx context.Context, interval time.Duration) {
	if s.store == nil {
		return
	}
	ticker := time.NewTicker(interval)
	defer ticker.Stop()
	for {
		n, err := s.Move(ctx)
		if n > 0 {
			slog.Info("moved files to the file store", "files", n)
		}
		if err != nil {
			slog.Error("move files", "err", err)
		}
		if err := s.Sweep(ctx, time.Now()); err != nil {
			slog.Error("sweep file store", "err", err)
		}
		select {
		case <-ctx.Done():
			return
		case <-ticker.C:
		}
	}
}

// Move copies every file still in the database to the store, then removes
// it from the database. A file is only removed once the store has it, so
// stopping halfway loses nothing. It returns how many files moved.
func (s *Service) Move(ctx context.Context) (int, error) {
	if s.store == nil {
		return 0, nil
	}
	total := 0
	for _, k := range kinds {
		n, err := s.moveKind(ctx, k)
		total += n
		if err != nil {
			return total, fmt.Errorf("%s: %w", k.name, err)
		}
	}
	n, err := s.moveVideos(ctx)
	total += n
	if err != nil {
		return total, fmt.Errorf("%s: %w", videosName, err)
	}
	return total, nil
}

type fileRecord struct {
	ID   string `bson:"_id"`
	Type string `bson:"type"`
	Data []byte `bson:"data"`
}

func (s *Service) moveKind(ctx context.Context, k kind) (int, error) {
	coll := s.db.Collection(k.collection)
	files := filestore.Files{Store: s.store, Prefix: k.prefix}
	moved := 0
	for {
		// A few at a time keeps memory low: each file can be 5 MB.
		cur, err := coll.Find(ctx, bson.M{"data": bson.M{"$exists": true}},
			options.Find().SetSort(bson.D{{Key: "created_at", Value: 1}}).SetLimit(8).
				SetProjection(bson.M{"_id": 1, "type": 1, "data": 1}))
		if err != nil {
			return moved, fmt.Errorf("find files: %w", err)
		}
		var batch []fileRecord
		if err := cur.All(ctx, &batch); err != nil {
			return moved, fmt.Errorf("read files: %w", err)
		}
		if len(batch) == 0 {
			return moved, nil
		}
		for _, f := range batch {
			if err := s.store.Put(ctx, files.Key(f.ID), f.Type, f.Data); err != nil {
				return moved, err
			}
			// Matching on data still being there means a record changed
			// meanwhile is left alone; if it was deleted, the sweep clears
			// the copy.
			_, err := coll.UpdateOne(ctx, bson.M{"_id": f.ID, "data": bson.M{"$exists": true}}, bson.M{
				"$unset": bson.M{"data": ""},
				"$set":   bson.M{"size": len(f.Data)},
			})
			if err != nil {
				return moved, fmt.Errorf("clear moved file: %w", err)
			}
			moved++
		}
	}
}

func (s *Service) moveVideos(ctx context.Context) (int, error) {
	moved := 0
	for {
		cur, err := s.videos.Find(ctx, bson.M{}, options.GridFSFind().SetLimit(4))
		if err != nil {
			return moved, fmt.Errorf("find videos: %w", err)
		}
		var batch []mongo.GridFSFile
		if err := cur.All(ctx, &batch); err != nil {
			return moved, fmt.Errorf("read videos: %w", err)
		}
		if len(batch) == 0 {
			return moved, nil
		}
		for _, f := range batch {
			id, ok := f.ID.(string)
			if !ok {
				return moved, fmt.Errorf("video with unexpected ID %v", f.ID)
			}
			stream, err := s.videos.OpenDownloadStream(ctx, id)
			if err != nil {
				return moved, fmt.Errorf("open video %s: %w", id, err)
			}
			data, err := io.ReadAll(stream)
			stream.Close()
			if err != nil {
				return moved, fmt.Errorf("read video %s: %w", id, err)
			}
			typ, _ := f.Metadata.Lookup("type").StringValueOK()
			if err := s.store.Put(ctx, filestore.PrefixJobVideos+"/"+id, typ, data); err != nil {
				return moved, err
			}
			if err := s.videos.Delete(ctx, id); err != nil && !errors.Is(err, mongo.ErrFileNotFound) {
				return moved, fmt.Errorf("delete moved video %s: %w", id, err)
			}
			moved++
		}
	}
}

// Sweep removes stored files whose record is gone: deleted photos and
// documents, chat files never sent, and the files of deleted accounts.
func (s *Service) Sweep(ctx context.Context, now time.Time) error {
	if s.store == nil {
		return nil
	}
	for _, k := range kinds {
		coll := s.db.Collection(k.collection)
		err := s.sweepPrefix(ctx, k.prefix, now, func(ids []string) (map[string]bool, error) {
			return existing(ctx, coll, "_id", ids)
		})
		if err != nil {
			return fmt.Errorf("%s: %w", k.name, err)
		}
	}
	jobs := s.db.Collection(mongodb.Jobs)
	err := s.sweepPrefix(ctx, filestore.PrefixJobVideos, now, func(ids []string) (map[string]bool, error) {
		return existing(ctx, jobs, "video_ids", ids)
	})
	if err != nil {
		return fmt.Errorf("%s: %w", videosName, err)
	}
	return nil
}

// existing says which of ids appear in field of some record.
func existing(ctx context.Context, coll *mongo.Collection, field string, ids []string) (map[string]bool, error) {
	var found []string
	err := coll.Distinct(ctx, field, bson.M{field: bson.M{"$in": ids}}).Decode(&found)
	if err != nil {
		return nil, fmt.Errorf("look up files: %w", err)
	}
	in := make(map[string]bool, len(found))
	for _, id := range found {
		in[id] = true
	}
	return in, nil
}

func (s *Service) sweepPrefix(ctx context.Context, prefix string, now time.Time,
	used func(ids []string) (map[string]bool, error)) error {
	const batchSize = 200
	var batch []string
	flush := func() error {
		if len(batch) == 0 {
			return nil
		}
		in, err := used(batch)
		if err != nil {
			return err
		}
		for _, id := range batch {
			if !in[id] {
				if err := s.store.Delete(ctx, prefix+"/"+id); err != nil {
					return err
				}
			}
		}
		batch = batch[:0]
		return nil
	}
	err := s.store.List(ctx, prefix+"/", func(f filestore.Info) error {
		if now.Sub(f.Modified) < sweepAfter {
			return nil
		}
		batch = append(batch, f.Key[len(prefix)+1:])
		if len(batch) == batchSize {
			return flush()
		}
		return nil
	})
	if err != nil {
		return err
	}
	return flush()
}

// KindUsage is how much of one sort of file is still in the database.
type KindUsage struct {
	Kind  string `json:"kind"`
	Files int64  `json:"files"`
	Bytes int64  `json:"bytes"`
}

// Usage is how full the database is.
type Usage struct {
	// DatabaseBytes counts data and indexes before compression, the
	// figure hosted plans measure.
	DatabaseBytes int64 `json:"database_bytes"`
	LimitBytes    int64 `json:"limit_bytes"`
	// Store says where new files go. Empty means the database.
	Store string `json:"store"`
	// InDatabase is the files whose contents are still in the database.
	InDatabase []KindUsage `json:"in_database"`
}

// Usage measures the database and the files still in it.
func (s *Service) Usage(ctx context.Context) (*Usage, error) {
	var stats struct {
		DataSize  float64 `bson:"dataSize"`
		IndexSize float64 `bson:"indexSize"`
	}
	if err := s.db.RunCommand(ctx, bson.D{{Key: "dbStats", Value: 1}}).Decode(&stats); err != nil {
		return nil, fmt.Errorf("database stats: %w", err)
	}
	u := &Usage{DatabaseBytes: int64(stats.DataSize + stats.IndexSize), LimitBytes: s.limit, InDatabase: []KindUsage{}}
	if s.store != nil {
		u.Store = s.store.Name()
	}
	for _, k := range kinds {
		n, b, err := sumFiles(ctx, s.db.Collection(k.collection),
			bson.M{"$match": bson.M{"data": bson.M{"$exists": true}}}, bson.M{"$binarySize": "$data"})
		if err != nil {
			return nil, fmt.Errorf("%s: %w", k.name, err)
		}
		u.InDatabase = append(u.InDatabase, KindUsage{Kind: k.name, Files: n, Bytes: b})
	}
	n, b, err := sumFiles(ctx, s.db.Collection(mongodb.JobVideos+".files"), bson.M{"$match": bson.M{}}, "$length")
	if err != nil {
		return nil, fmt.Errorf("%s: %w", videosName, err)
	}
	u.InDatabase = append(u.InDatabase, KindUsage{Kind: videosName, Files: n, Bytes: b})
	return u, nil
}

func sumFiles(ctx context.Context, coll *mongo.Collection, match bson.M, size any) (int64, int64, error) {
	cur, err := coll.Aggregate(ctx, bson.A{
		match,
		bson.M{"$group": bson.M{"_id": nil, "files": bson.M{"$sum": 1}, "bytes": bson.M{"$sum": size}}},
	})
	if err != nil {
		return 0, 0, fmt.Errorf("count files: %w", err)
	}
	var rows []struct {
		Files int64 `bson:"files"`
		Bytes int64 `bson:"bytes"`
	}
	if err := cur.All(ctx, &rows); err != nil {
		return 0, 0, fmt.Errorf("count files: %w", err)
	}
	if len(rows) == 0 {
		return 0, 0, nil
	}
	return rows[0].Files, rows[0].Bytes, nil
}
