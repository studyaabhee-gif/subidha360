package httpx

import "net/http"

// DevCORS lets the web build of the app, served from another port, call the
// API. Development only: phones don't use CORS, and in production this would
// let any website call the API from a user's browser.
func DevCORS(next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		h := w.Header()
		h.Set("Access-Control-Allow-Origin", "*")
		// Every header the app sends must be listed, or browsers block the
		// request. X-Device-ID is the install ID sent for fraud checks.
		h.Set("Access-Control-Allow-Headers", "Authorization, Content-Type, X-Device-ID")
		h.Set("Access-Control-Allow-Methods", "GET, POST, PUT, PATCH, DELETE, OPTIONS")
		if r.Method == http.MethodOptions {
			w.WriteHeader(http.StatusNoContent)
			return
		}
		next.ServeHTTP(w, r)
	})
}
