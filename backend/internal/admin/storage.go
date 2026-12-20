package admin

import (
	"net/http"

	"subidha360/backend/internal/platform/httpx"
)

// handleStorage reports how full the database is, and how many files are
// still in it waiting to move to the file store.
func (s *Service) handleStorage(w http.ResponseWriter, r *http.Request) {
	u, err := s.usage(r.Context())
	if err != nil {
		httpx.Error(w, err)
		return
	}
	httpx.JSON(w, http.StatusOK, u)
}
