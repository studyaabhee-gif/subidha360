package repeat

import (
	"net/http"

	"subidha360/backend/internal/auth"
	"subidha360/backend/internal/platform/httpx"
)

// Routes registers the regular booking endpoints.
func (s *Service) Routes(mux *http.ServeMux, a *auth.Service) {
	mux.Handle("POST /v1/jobs/{id}/repeat", a.Require(s.handleCreate))
	mux.Handle("GET /v1/jobs/{id}/repeat", a.Require(s.handleFromJob))
	mux.Handle("GET /v1/me/repeats", a.Require(s.handleList))
	mux.Handle("PATCH /v1/me/repeats/{id}", a.Require(s.handlePause))
	mux.Handle("POST /v1/me/repeats/{id}/skip", a.Require(s.handleSkip))
	mux.Handle("DELETE /v1/me/repeats/{id}", a.Require(s.handleDelete))
}

func (s *Service) handleCreate(w http.ResponseWriter, r *http.Request) {
	var in CreateInput
	if err := httpx.Decode(w, r, &in); err != nil {
		httpx.Error(w, err)
		return
	}
	p, err := s.Create(r.Context(), auth.UserID(r.Context()), r.PathValue("id"), in)
	if err != nil {
		httpx.Error(w, err)
		return
	}
	httpx.JSON(w, http.StatusCreated, p)
}

func (s *Service) handleFromJob(w http.ResponseWriter, r *http.Request) {
	p, err := s.FromJob(r.Context(), auth.UserID(r.Context()), r.PathValue("id"))
	if err != nil {
		httpx.Error(w, err)
		return
	}
	httpx.JSON(w, http.StatusOK, p)
}

func (s *Service) handleList(w http.ResponseWriter, r *http.Request) {
	rows, err := s.List(r.Context(), auth.UserID(r.Context()))
	if err != nil {
		httpx.Error(w, err)
		return
	}
	httpx.JSON(w, http.StatusOK, rows)
}

func (s *Service) handlePause(w http.ResponseWriter, r *http.Request) {
	var req struct {
		Paused bool `json:"paused"`
	}
	if err := httpx.Decode(w, r, &req); err != nil {
		httpx.Error(w, err)
		return
	}
	p, err := s.SetPaused(r.Context(), auth.UserID(r.Context()), r.PathValue("id"), req.Paused)
	if err != nil {
		httpx.Error(w, err)
		return
	}
	httpx.JSON(w, http.StatusOK, p)
}

func (s *Service) handleSkip(w http.ResponseWriter, r *http.Request) {
	p, err := s.Skip(r.Context(), auth.UserID(r.Context()), r.PathValue("id"))
	if err != nil {
		httpx.Error(w, err)
		return
	}
	httpx.JSON(w, http.StatusOK, p)
}

func (s *Service) handleDelete(w http.ResponseWriter, r *http.Request) {
	if err := s.Delete(r.Context(), auth.UserID(r.Context()), r.PathValue("id")); err != nil {
		httpx.Error(w, err)
		return
	}
	w.WriteHeader(http.StatusNoContent)
}
