package chat

import (
	"errors"
	"io"
	"net/http"
	"strconv"

	"subidha360/backend/internal/apperr"
	"subidha360/backend/internal/auth"
	"subidha360/backend/internal/platform/httpx"
)

// Routes registers chat endpoints.
func (s *Service) Routes(mux *http.ServeMux, a *auth.Service) {
	mux.Handle("GET /v1/chats", a.Require(s.handleList))
	mux.Handle("GET /v1/chats/unread", a.Require(s.handleUnread))
	mux.Handle("GET /v1/chats/settings", a.Require(s.handleSettings))
	mux.Handle("POST /v1/jobs/{id}/chat", a.Require(s.handleStart))
	// A customer messages a provider they saved, without a job.
	mux.Handle("POST /v1/me/favorites/{id}/chat", a.Require(s.handleStartDirect))
	mux.Handle("GET /v1/chats/{id}", a.Require(s.handleView))
	mux.Handle("GET /v1/chats/{id}/messages", a.Require(s.handleMessages))
	mux.Handle("POST /v1/chats/{id}/messages", a.Require(s.handleSend))
	mux.Handle("PATCH /v1/chats/{id}/messages/{mid}", a.Require(s.handleEdit))
	mux.Handle("DELETE /v1/chats/{id}/messages/{mid}", a.Require(s.handleDelete))
	mux.Handle("PUT /v1/chats/{id}/messages/{mid}/reaction", a.Require(s.handleReact))
	mux.Handle("DELETE /v1/chats/{id}/messages/{mid}/reaction", a.Require(s.handleReact))
	mux.Handle("POST /v1/chats/{id}/messages/{mid}/report", a.Require(s.handleReport))
	mux.Handle("POST /v1/chats/{id}/messages/{mid}/translate", a.Require(s.handleTranslate))
	mux.Handle("POST /v1/chats/{id}/files", a.Require(s.handleUpload))
	mux.Handle("GET /v1/chats/{id}/files/{fid}", a.Require(s.handleFile))
	mux.Handle("POST /v1/chats/{id}/read", a.Require(s.handleRead))
	mux.Handle("POST /v1/chats/{id}/call", a.Require(s.handleCallSignal))
	mux.Handle("PUT /v1/chats/{id}/block", a.Require(s.handleBlock(true)))
	mux.Handle("DELETE /v1/chats/{id}/block", a.Require(s.handleBlock(false)))
	mux.Handle("PUT /v1/chats/{id}/mute", a.Require(s.handleMute(true)))
	mux.Handle("DELETE /v1/chats/{id}/mute", a.Require(s.handleMute(false)))
	// Admins deciding a dispute can open any file sent in the job's chats.
	mux.Handle("GET /v1/admin/jobs/{id}/files/{fid}", a.RequireAdmin(s.handleAdminFile))
}

func (s *Service) handleList(w http.ResponseWriter, r *http.Request) {
	rows, err := s.List(r.Context(), auth.UserID(r.Context()))
	if err != nil {
		httpx.Error(w, err)
		return
	}
	httpx.JSON(w, http.StatusOK, rows)
}

func (s *Service) handleUnread(w http.ResponseWriter, r *http.Request) {
	total, byJob, err := s.Unread(r.Context(), auth.UserID(r.Context()))
	if err != nil {
		httpx.Error(w, err)
		return
	}
	httpx.JSON(w, http.StatusOK, map[string]any{"total": total, "jobs": byJob})
}

func (s *Service) handleSettings(w http.ResponseWriter, _ *http.Request) {
	httpx.JSON(w, http.StatusOK, s.Settings())
}

func (s *Service) handleStart(w http.ResponseWriter, r *http.Request) {
	var req struct {
		ProviderID string `json:"provider_id"`
	}
	if err := httpx.Decode(w, r, &req); err != nil {
		httpx.Error(w, err)
		return
	}
	v, err := s.Start(r.Context(), auth.UserID(r.Context()), r.PathValue("id"), req.ProviderID)
	if err != nil {
		httpx.Error(w, err)
		return
	}
	httpx.JSON(w, http.StatusOK, v)
}

func (s *Service) handleStartDirect(w http.ResponseWriter, r *http.Request) {
	v, err := s.StartDirect(r.Context(), auth.UserID(r.Context()), r.PathValue("id"))
	if err != nil {
		httpx.Error(w, err)
		return
	}
	httpx.JSON(w, http.StatusOK, v)
}

func (s *Service) handleView(w http.ResponseWriter, r *http.Request) {
	v, err := s.View(r.Context(), auth.UserID(r.Context()), r.PathValue("id"))
	if err != nil {
		httpx.Error(w, err)
		return
	}
	httpx.JSON(w, http.StatusOK, v)
}

func (s *Service) handleMessages(w http.ResponseWriter, r *http.Request) {
	q := r.URL.Query()
	limit, _ := strconv.Atoi(q.Get("limit"))
	p, err := s.Messages(r.Context(), auth.UserID(r.Context()), r.PathValue("id"), q.Get("before"), limit)
	if err != nil {
		httpx.Error(w, err)
		return
	}
	httpx.JSON(w, http.StatusOK, p)
}

func (s *Service) handleSend(w http.ResponseWriter, r *http.Request) {
	var req SendInput
	if err := httpx.Decode(w, r, &req); err != nil {
		httpx.Error(w, err)
		return
	}
	m, err := s.Send(r.Context(), auth.UserID(r.Context()), r.PathValue("id"), req)
	if err != nil {
		httpx.Error(w, err)
		return
	}
	httpx.JSON(w, http.StatusCreated, m)
}

func (s *Service) handleEdit(w http.ResponseWriter, r *http.Request) {
	var req struct {
		Body string `json:"body"`
	}
	if err := httpx.Decode(w, r, &req); err != nil {
		httpx.Error(w, err)
		return
	}
	m, err := s.Edit(r.Context(), auth.UserID(r.Context()), r.PathValue("id"), r.PathValue("mid"), req.Body)
	if err != nil {
		httpx.Error(w, err)
		return
	}
	httpx.JSON(w, http.StatusOK, m)
}

// handleReact sets a reaction with PUT {"emoji": "👍"} and removes it with
// DELETE.
func (s *Service) handleReact(w http.ResponseWriter, r *http.Request) {
	var req struct {
		Emoji string `json:"emoji"`
	}
	if r.Method == http.MethodPut {
		if err := httpx.Decode(w, r, &req); err != nil {
			httpx.Error(w, err)
			return
		}
		if req.Emoji == "" {
			httpx.Error(w, apperr.BadRequest("invalid_reaction", "pick one of the offered reactions"))
			return
		}
	}
	m, err := s.React(r.Context(), auth.UserID(r.Context()), r.PathValue("id"), r.PathValue("mid"), req.Emoji)
	if err != nil {
		httpx.Error(w, err)
		return
	}
	httpx.JSON(w, http.StatusOK, m)
}

func (s *Service) handleDelete(w http.ResponseWriter, r *http.Request) {
	m, err := s.Delete(r.Context(), auth.UserID(r.Context()), r.PathValue("id"), r.PathValue("mid"))
	if err != nil {
		httpx.Error(w, err)
		return
	}
	httpx.JSON(w, http.StatusOK, m)
}

func (s *Service) handleReport(w http.ResponseWriter, r *http.Request) {
	var req struct {
		Reason  string `json:"reason"`
		Details string `json:"details"`
	}
	if err := httpx.Decode(w, r, &req); err != nil {
		httpx.Error(w, err)
		return
	}
	f, err := s.Report(r.Context(), auth.UserID(r.Context()), r.PathValue("id"), r.PathValue("mid"), req.Reason, req.Details)
	if err != nil {
		httpx.Error(w, err)
		return
	}
	httpx.JSON(w, http.StatusCreated, f)
}

func (s *Service) handleTranslate(w http.ResponseWriter, r *http.Request) {
	var req struct {
		To string `json:"to"`
	}
	if err := httpx.Decode(w, r, &req); err != nil {
		httpx.Error(w, err)
		return
	}
	text, err := s.Translate(r.Context(), auth.UserID(r.Context()), r.PathValue("id"), r.PathValue("mid"), req.To)
	if err != nil {
		httpx.Error(w, err)
		return
	}
	httpx.JSON(w, http.StatusOK, map[string]string{"text": text, "to": req.To})
}

func (s *Service) handleUpload(w http.ResponseWriter, r *http.Request) {
	data, err := io.ReadAll(http.MaxBytesReader(w, r.Body, maxFileBytes))
	if err != nil {
		var tooBig *http.MaxBytesError
		if errors.As(err, &tooBig) {
			httpx.Error(w, apperr.New(http.StatusRequestEntityTooLarge, "file_too_large", "files can be up to 5 MB"))
			return
		}
		httpx.Error(w, apperr.BadRequest("invalid_file", "the file could not be read"))
		return
	}
	q := r.URL.Query()
	duration, _ := strconv.Atoi(q.Get("duration_ms"))
	a, err := s.Upload(r.Context(), auth.UserID(r.Context()), r.PathValue("id"), q.Get("kind"), data, duration)
	if err != nil {
		httpx.Error(w, err)
		return
	}
	httpx.JSON(w, http.StatusCreated, a)
}

func (s *Service) handleFile(w http.ResponseWriter, r *http.Request) {
	typ, data, err := s.File(r.Context(), auth.UserID(r.Context()), r.PathValue("id"), r.PathValue("fid"))
	if err != nil {
		httpx.Error(w, err)
		return
	}
	ServeFile(w, typ, data)
}

// ServeFile writes a chat attachment. Files never change, so apps may keep
// them for a day.
func ServeFile(w http.ResponseWriter, typ string, data []byte) {
	h := w.Header()
	h.Set("Content-Type", typ)
	h.Set("X-Content-Type-Options", "nosniff")
	h.Set("Cache-Control", "private, max-age=86400")
	w.Write(data)
}

func (s *Service) handleAdminFile(w http.ResponseWriter, r *http.Request) {
	typ, data, err := s.FileForAdmin(r.Context(), r.PathValue("id"), r.PathValue("fid"))
	if err != nil {
		httpx.Error(w, err)
		return
	}
	ServeFile(w, typ, data)
}

func (s *Service) handleRead(w http.ResponseWriter, r *http.Request) {
	if err := s.MarkRead(r.Context(), auth.UserID(r.Context()), r.PathValue("id")); err != nil {
		httpx.Error(w, err)
		return
	}
	w.WriteHeader(http.StatusNoContent)
}

func (s *Service) handleBlock(blocked bool) http.HandlerFunc {
	return func(w http.ResponseWriter, r *http.Request) {
		v, err := s.SetBlocked(r.Context(), auth.UserID(r.Context()), r.PathValue("id"), blocked)
		if err != nil {
			httpx.Error(w, err)
			return
		}
		httpx.JSON(w, http.StatusOK, v)
	}
}

func (s *Service) handleMute(muted bool) http.HandlerFunc {
	return func(w http.ResponseWriter, r *http.Request) {
		v, err := s.SetMuted(r.Context(), auth.UserID(r.Context()), r.PathValue("id"), muted)
		if err != nil {
			httpx.Error(w, err)
			return
		}
		httpx.JSON(w, http.StatusOK, v)
	}
}

// handleCallSignal takes the few call signals a phone sends while the app is
// closed and has no live connection: that it is ringing, or that the person
// declined from the phone's incoming-call screen.
func (s *Service) handleCallSignal(w http.ResponseWriter, r *http.Request) {
	var sig callSignal
	if err := httpx.Decode(w, r, &sig); err != nil {
		httpx.Error(w, err)
		return
	}
	if sig.Action != "ringing" && sig.Action != "decline" {
		httpx.Error(w, apperr.BadRequest("invalid_call", "only ringing and decline can be sent this way"))
		return
	}
	if err := s.relayCall(r.Context(), auth.UserID(r.Context()), r.PathValue("id"), sig); err != nil {
		httpx.Error(w, err)
		return
	}
	w.WriteHeader(http.StatusNoContent)
}
