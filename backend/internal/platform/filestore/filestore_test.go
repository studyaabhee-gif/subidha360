package filestore

import (
	"context"
	"errors"
	"testing"
)

func TestDir(t *testing.T) {
	ctx := context.Background()
	d, err := NewDir(t.TempDir())
	if err != nil {
		t.Fatal(err)
	}
	if err := d.Put(ctx, "chat/a", "image/png", []byte("one")); err != nil {
		t.Fatal(err)
	}
	if err := d.Put(ctx, "chat/a", "image/png", []byte("two")); err != nil {
		t.Fatal(err)
	}
	got, err := Read(ctx, d, "chat/a")
	if err != nil || string(got) != "two" {
		t.Fatalf("read = %q, %v", got, err)
	}
	if _, err := d.Open(ctx, "chat/missing"); !errors.Is(err, ErrNotFound) {
		t.Fatalf("missing = %v", err)
	}
	for _, bad := range []string{"../escape", "/abs", "", "a/../../b"} {
		if err := d.Put(ctx, bad, "", nil); err == nil {
			t.Fatalf("key %q accepted", bad)
		}
	}
	d.Put(ctx, "gallery/b", "image/png", []byte("x"))
	var keys []string
	if err := d.List(ctx, "chat/", func(i Info) error { keys = append(keys, i.Key); return nil }); err != nil {
		t.Fatal(err)
	}
	if len(keys) != 1 || keys[0] != "chat/a" {
		t.Fatalf("list = %v", keys)
	}
	if err := d.Delete(ctx, "chat/a"); err != nil {
		t.Fatal(err)
	}
	if err := d.Delete(ctx, "chat/a"); err != nil {
		t.Fatalf("second delete = %v", err)
	}
}

func TestFilesWithoutStore(t *testing.T) {
	f := Files{Prefix: PrefixChat}
	inline, err := f.Keep(context.Background(), "id", "image/png", []byte("x"))
	if err != nil || string(inline) != "x" {
		t.Fatalf("keep = %q, %v", inline, err)
	}
	if _, err := f.Load(context.Background(), "id", nil); !errors.Is(err, ErrNotFound) {
		t.Fatalf("load = %v", err)
	}
}
