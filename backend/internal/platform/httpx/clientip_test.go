package httpx

import (
	"net/http/httptest"
	"testing"
)

func TestClientIP(t *testing.T) {
	r := httptest.NewRequest("GET", "/", nil)
	r.RemoteAddr = "203.0.113.7:51234"
	r.Header.Set("X-Forwarded-For", "1.2.3.4, 198.51.100.9")

	// Without a proxy the header is the visitor's own words, so it is ignored.
	if got := ClientIP(r, false); got != "203.0.113.7" {
		t.Fatalf("direct = %q", got)
	}
	// Behind Caddy, only the last entry, which Caddy added, is trusted.
	if got := ClientIP(r, true); got != "198.51.100.9" {
		t.Fatalf("proxied = %q", got)
	}
	r.Header.Del("X-Forwarded-For")
	if got := ClientIP(r, true); got != "203.0.113.7" {
		t.Fatalf("proxied without header = %q", got)
	}
}
