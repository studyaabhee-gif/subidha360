package httpx

import (
	"net"
	"net/http"
	"strings"
)

// ClientIP is the address a request came from. With trustProxy, it reads the
// last X-Forwarded-For entry, which our own proxy (Caddy) adds; earlier
// entries are written by the visitor and cannot be trusted. Without a proxy
// trustProxy must stay off, or anyone could claim any address.
func ClientIP(r *http.Request, trustProxy bool) string {
	if fwd := r.Header.Get("X-Forwarded-For"); trustProxy && fwd != "" {
		parts := strings.Split(fwd, ",")
		if last := strings.TrimSpace(parts[len(parts)-1]); last != "" {
			return last
		}
	}
	host, _, err := net.SplitHostPort(r.RemoteAddr)
	if err != nil {
		return r.RemoteAddr
	}
	return host
}
