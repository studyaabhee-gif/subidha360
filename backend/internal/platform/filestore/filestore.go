// Package filestore keeps uploaded files (photos, ID documents, chat files
// and job videos) outside the database, where storage costs a fraction as
// much. Two kinds of store are offered: S3-compatible storage, such as
// Cloudflare R2, and a folder on the server.
package filestore

import (
	"bytes"
	"context"
	"errors"
	"fmt"
	"io"
	"io/fs"
	"os"
	"path/filepath"
	"strings"
	"time"

	"github.com/minio/minio-go/v7"
	"github.com/minio/minio-go/v7/pkg/credentials"
)

// ErrNotFound is returned for a key the store does not hold.
var ErrNotFound = errors.New("file not found")

// Info describes a stored file.
type Info struct {
	Key      string
	Size     int64
	Modified time.Time
}

// Object is an open file. It can seek, which video players need.
type Object interface {
	io.ReadSeekCloser
	Info() Info
}

// Store holds files by key. Keys look like "job-photos/<id>".
type Store interface {
	// Name says where files go, for the admin storage panel.
	Name() string
	Put(ctx context.Context, key, contentType string, data []byte) error
	// Open returns ErrNotFound when the key is missing.
	Open(ctx context.Context, key string) (Object, error)
	// Delete removes a file. A missing key is not an error.
	Delete(ctx context.Context, key string) error
	// List calls fn for each file whose key starts with prefix.
	List(ctx context.Context, prefix string, fn func(Info) error) error
}

// Read returns a whole file.
func Read(ctx context.Context, s Store, key string) ([]byte, error) {
	o, err := s.Open(ctx, key)
	if err != nil {
		return nil, err
	}
	defer o.Close()
	return io.ReadAll(o)
}

// S3 keeps files in an S3-compatible bucket.
type S3 struct {
	client *minio.Client
	bucket string
	host   string
}

// NewS3 connects to a bucket. endpoint is a host name, such as
// <account>.r2.cloudflarestorage.com, or a URL; plain http:// is allowed
// only for a local test server.
func NewS3(endpoint, bucket, accessKey, secretKey, region string) (*S3, error) {
	secure := true
	host := endpoint
	switch {
	case strings.HasPrefix(endpoint, "https://"):
		host = strings.TrimPrefix(endpoint, "https://")
	case strings.HasPrefix(endpoint, "http://"):
		host, secure = strings.TrimPrefix(endpoint, "http://"), false
	}
	host = strings.TrimSuffix(host, "/")
	client, err := minio.New(host, &minio.Options{
		Creds:  credentials.NewStaticV4(accessKey, secretKey, ""),
		Secure: secure,
		Region: region,
	})
	if err != nil {
		return nil, fmt.Errorf("file store: %w", err)
	}
	return &S3{client: client, bucket: bucket, host: host}, nil
}

// Check makes sure the bucket can be reached, so a wrong setting shows at
// start-up rather than on the first upload.
func (s *S3) Check(ctx context.Context) error {
	ok, err := s.client.BucketExists(ctx, s.bucket)
	if err != nil {
		return fmt.Errorf("file store %s: %w", s.host, err)
	}
	if !ok {
		return fmt.Errorf("file store %s: bucket %q not found", s.host, s.bucket)
	}
	return nil
}

func (s *S3) Name() string { return "S3 bucket " + s.bucket + " at " + s.host }

func (s *S3) Put(ctx context.Context, key, contentType string, data []byte) error {
	_, err := s.client.PutObject(ctx, s.bucket, key, bytes.NewReader(data), int64(len(data)),
		minio.PutObjectOptions{ContentType: contentType})
	if err != nil {
		return fmt.Errorf("store %s: %w", key, err)
	}
	return nil
}

func notFound(err error) bool {
	return minio.ToErrorResponse(err).Code == minio.NoSuchKey
}

type s3Object struct {
	*minio.Object
	info Info
}

func (o s3Object) Info() Info { return o.info }

func (s *S3) Open(ctx context.Context, key string) (Object, error) {
	o, err := s.client.GetObject(ctx, s.bucket, key, minio.GetObjectOptions{})
	if err != nil {
		return nil, fmt.Errorf("open %s: %w", key, err)
	}
	// GetObject is lazy; Stat makes the request and reports a missing key.
	st, err := o.Stat()
	if err != nil {
		o.Close()
		if notFound(err) {
			return nil, ErrNotFound
		}
		return nil, fmt.Errorf("open %s: %w", key, err)
	}
	return s3Object{Object: o, info: Info{Key: key, Size: st.Size, Modified: st.LastModified}}, nil
}

func (s *S3) Delete(ctx context.Context, key string) error {
	err := s.client.RemoveObject(ctx, s.bucket, key, minio.RemoveObjectOptions{})
	if err != nil && !notFound(err) {
		return fmt.Errorf("delete %s: %w", key, err)
	}
	return nil
}

func (s *S3) List(ctx context.Context, prefix string, fn func(Info) error) error {
	ctx, cancel := context.WithCancel(ctx)
	defer cancel()
	for o := range s.client.ListObjects(ctx, s.bucket, minio.ListObjectsOptions{Prefix: prefix, Recursive: true}) {
		if o.Err != nil {
			return fmt.Errorf("list %s: %w", prefix, o.Err)
		}
		if err := fn(Info{Key: o.Key, Size: o.Size, Modified: o.LastModified}); err != nil {
			return err
		}
	}
	return nil
}

// Dir keeps files in a folder: for tests, and for a single server with its
// own backed-up disk.
type Dir struct{ root string }

func NewDir(root string) (*Dir, error) {
	if err := os.MkdirAll(root, 0o700); err != nil {
		return nil, fmt.Errorf("file store: %w", err)
	}
	return &Dir{root: root}, nil
}

func (d *Dir) Name() string { return "folder " + d.root }

// path refuses keys that would reach outside the folder.
func (d *Dir) path(key string) (string, error) {
	if key == "" || !fs.ValidPath(key) {
		return "", fmt.Errorf("invalid file key %q", key)
	}
	return filepath.Join(d.root, filepath.FromSlash(key)), nil
}

func (d *Dir) Put(_ context.Context, key, _ string, data []byte) error {
	p, err := d.path(key)
	if err != nil {
		return err
	}
	if err := os.MkdirAll(filepath.Dir(p), 0o700); err != nil {
		return fmt.Errorf("store %s: %w", key, err)
	}
	// Writing beside it and renaming means readers never see half a file.
	tmp, err := os.CreateTemp(filepath.Dir(p), ".upload-*")
	if err != nil {
		return fmt.Errorf("store %s: %w", key, err)
	}
	_, werr := tmp.Write(data)
	cerr := tmp.Close()
	if err := errors.Join(werr, cerr); err != nil {
		os.Remove(tmp.Name())
		return fmt.Errorf("store %s: %w", key, err)
	}
	if err := os.Rename(tmp.Name(), p); err != nil {
		os.Remove(tmp.Name())
		return fmt.Errorf("store %s: %w", key, err)
	}
	return nil
}

type dirObject struct {
	*os.File
	info Info
}

func (o dirObject) Info() Info { return o.info }

func (d *Dir) Open(_ context.Context, key string) (Object, error) {
	p, err := d.path(key)
	if err != nil {
		return nil, err
	}
	f, err := os.Open(p)
	if errors.Is(err, fs.ErrNotExist) {
		return nil, ErrNotFound
	}
	if err != nil {
		return nil, fmt.Errorf("open %s: %w", key, err)
	}
	st, err := f.Stat()
	if err != nil {
		f.Close()
		return nil, fmt.Errorf("open %s: %w", key, err)
	}
	return dirObject{File: f, info: Info{Key: key, Size: st.Size(), Modified: st.ModTime()}}, nil
}

func (d *Dir) Delete(_ context.Context, key string) error {
	p, err := d.path(key)
	if err != nil {
		return err
	}
	if err := os.Remove(p); err != nil && !errors.Is(err, fs.ErrNotExist) {
		return fmt.Errorf("delete %s: %w", key, err)
	}
	return nil
}

func (d *Dir) List(ctx context.Context, prefix string, fn func(Info) error) error {
	err := filepath.WalkDir(d.root, func(p string, e fs.DirEntry, err error) error {
		if err != nil {
			return err
		}
		if err := ctx.Err(); err != nil {
			return err
		}
		if e.IsDir() || strings.HasPrefix(e.Name(), ".upload-") {
			return nil
		}
		rel, err := filepath.Rel(d.root, p)
		if err != nil {
			return err
		}
		key := filepath.ToSlash(rel)
		if !strings.HasPrefix(key, prefix) {
			return nil
		}
		st, err := e.Info()
		if err != nil {
			return err
		}
		return fn(Info{Key: key, Size: st.Size(), Modified: st.ModTime()})
	})
	if err != nil {
		return fmt.Errorf("list %s: %w", prefix, err)
	}
	return nil
}
