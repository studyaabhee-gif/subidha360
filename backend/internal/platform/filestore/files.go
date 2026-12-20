package filestore

import (
	"context"
	"log/slog"
)

// Files keeps one kind of file, such as job photos. With a store set up the
// contents go there under Prefix/<id>; without one they stay in the
// database record, as they did before stores existed. A record whose data
// is empty has its contents in the store.
type Files struct {
	Store  Store
	Prefix string
}

// Key is where a file with this ID is kept.
func (f Files) Key(id string) string { return f.Prefix + "/" + id }

// Keep stores data and returns what the database record should hold: nothing
// when the store took it, the data itself when there is no store.
func (f Files) Keep(ctx context.Context, id, contentType string, data []byte) ([]byte, error) {
	if f.Store == nil {
		return data, nil
	}
	if err := f.Store.Put(ctx, f.Key(id), contentType, data); err != nil {
		return nil, err
	}
	return nil, nil
}

// Load returns a file's contents: the record's own, or the store's.
func (f Files) Load(ctx context.Context, id string, inline []byte) ([]byte, error) {
	if len(inline) > 0 {
		return inline, nil
	}
	if f.Store == nil {
		return nil, ErrNotFound
	}
	return Read(ctx, f.Store, f.Key(id))
}

// Drop removes a stored file whose record was never written. Failures are
// only logged: the store sweep removes anything left behind.
func (f Files) Drop(ctx context.Context, id string) {
	if f.Store == nil {
		return
	}
	if err := f.Store.Delete(context.WithoutCancel(ctx), f.Key(id)); err != nil {
		slog.Warn("drop unused file", "key", f.Key(id), "err", err)
	}
}

// Where each kind of file is kept in a store.
const (
	PrefixChat      = "chat"
	PrefixJobPhotos = "job-photos"
	PrefixJobVideos = "job-videos"
	PrefixDocuments = "documents"
	PrefixGallery   = "gallery"
)
