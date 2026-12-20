package provider

import (
	"net/http"

	"subidha360/backend/internal/auth"
	"subidha360/backend/internal/catalog"
	"subidha360/backend/internal/platform/httpx"
	"subidha360/backend/internal/user"
)

// templateRoutes registers a provider's saved quote templates.
func (s *Service) templateRoutes(mux *http.ServeMux, a *auth.Service) {
	mux.Handle("GET /v1/me/quote-templates", a.Require(s.handleTemplates))
	mux.Handle("POST /v1/me/quote-templates", a.Require(s.handleAddTemplate))
	mux.Handle("PUT /v1/me/quote-templates/{id}", a.Require(s.handleUpdateTemplate))
	mux.Handle("DELETE /v1/me/quote-templates/{id}", a.Require(s.handleDeleteTemplate))
}

func (s *Service) handleTemplates(w http.ResponseWriter, r *http.Request) {
	rows, err := s.users.QuoteTemplates(r.Context(), auth.UserID(r.Context()))
	if err != nil {
		httpx.Error(w, err)
		return
	}
	httpx.JSON(w, http.StatusOK, rows)
}

func decodeTemplate(w http.ResponseWriter, r *http.Request) (user.QuoteTemplate, error) {
	var t user.QuoteTemplate
	if err := httpx.Decode(w, r, &t); err != nil {
		return t, err
	}
	return t, t.Clean(catalog.ValidCategory)
}

func (s *Service) handleAddTemplate(w http.ResponseWriter, r *http.Request) {
	t, err := decodeTemplate(w, r)
	if err != nil {
		httpx.Error(w, err)
		return
	}
	saved, err := s.users.AddQuoteTemplate(r.Context(), auth.UserID(r.Context()), t)
	if err != nil {
		httpx.Error(w, err)
		return
	}
	httpx.JSON(w, http.StatusCreated, saved)
}

func (s *Service) handleUpdateTemplate(w http.ResponseWriter, r *http.Request) {
	t, err := decodeTemplate(w, r)
	if err != nil {
		httpx.Error(w, err)
		return
	}
	saved, err := s.users.UpdateQuoteTemplate(r.Context(), auth.UserID(r.Context()), r.PathValue("id"), t)
	if err != nil {
		httpx.Error(w, err)
		return
	}
	httpx.JSON(w, http.StatusOK, saved)
}

func (s *Service) handleDeleteTemplate(w http.ResponseWriter, r *http.Request) {
	if err := s.users.DeleteQuoteTemplate(r.Context(), auth.UserID(r.Context()), r.PathValue("id")); err != nil {
		httpx.Error(w, err)
		return
	}
	w.WriteHeader(http.StatusNoContent)
}
