package chat

import (
	"context"
	"encoding/json"
	"fmt"
	"slices"
	"sync"
	"time"

	"subidha360/backend/internal/apperr"
	"subidha360/backend/internal/notify"
	"subidha360/backend/internal/realtime"
)

// permTTL is how long a "may this person signal in this chat" answer is
// reused. Typing sends a signal every few seconds, so asking the database
// each time would be wasteful. Blocking clears it at once.
const permTTL = 30 * time.Second

type perm struct {
	conv    *Conversation
	canSend map[string]bool
	until   time.Time
}

type permCache struct {
	mu    sync.Mutex
	items map[string]*perm
}

func newPermCache() *permCache { return &permCache{items: map[string]*perm{}} }

func (p *permCache) forget(convID string) {
	p.mu.Lock()
	defer p.mu.Unlock()
	delete(p.items, convID)
}

// allowed returns the conversation if userID may currently send in it.
func (s *Service) allowed(ctx context.Context, userID, convID string, fresh bool) (*Conversation, error) {
	now := s.now()
	s.cache.mu.Lock()
	item := s.cache.items[convID]
	if item != nil && now.After(item.until) {
		delete(s.cache.items, convID)
		item = nil
	}
	if len(s.cache.items) > 10000 {
		// Simple bound: start over rather than track ages.
		s.cache.items = map[string]*perm{}
	}
	var cached, known bool
	if item != nil && !fresh {
		cached, known = item.canSend[userID]
	}
	s.cache.mu.Unlock()
	if known {
		if !cached {
			return nil, apperr.Conflict("chat_closed", "this chat is closed")
		}
		return item.conv, nil
	}

	c, err := s.load(ctx, userID, convID)
	if err != nil {
		return nil, err
	}
	viewer, err := s.users.Get(ctx, userID)
	if err != nil {
		return nil, err
	}
	j, err := s.jobFor(ctx, c)
	if err != nil {
		return nil, err
	}
	ok, reason := s.state(ctx, c, j, viewer)

	s.cache.mu.Lock()
	if s.cache.items[convID] == nil {
		s.cache.items[convID] = &perm{conv: c, canSend: map[string]bool{}, until: now.Add(permTTL)}
	}
	s.cache.items[convID].canSend[userID] = ok
	s.cache.mu.Unlock()
	if !ok {
		return nil, closedError(reason)
	}
	return c, nil
}

// Call signals. The two apps set up the call between themselves; the server
// only passes these on, so it never hears the call.
var callActions = []string{"offer", "answer", "ice", "ringing", "end", "decline", "busy"}

type callSignal struct {
	Action string          `json:"action"`
	CallID string          `json:"call_id"`
	SDP    json.RawMessage `json:"sdp,omitempty"`
	ICE    json.RawMessage `json:"candidate,omitempty"`
}

// HandleClient deals with typing and call messages from apps.
func (s *Service) HandleClient(ctx context.Context, userID string, in realtime.Incoming) error {
	switch in.Type {
	case "typing":
		c, err := s.allowed(ctx, userID, in.Conv, false)
		if err != nil {
			return err
		}
		s.live.Publish(ctx, realtime.Event{Type: "chat.typing", Data: map[string]any{
			"conv_id": c.ID, "user_id": userID,
		}}, c.other(userID))
		return nil
	case "call":
		var sig callSignal
		if err := json.Unmarshal(in.Data, &sig); err != nil || !slices.Contains(callActions, sig.Action) || sig.CallID == "" || len(sig.CallID) > 64 {
			return apperr.BadRequest("invalid_call", "the call signal is not valid")
		}
		// Starting a call always checks afresh, so a new block applies at once.
		c, err := s.allowed(ctx, userID, in.Conv, sig.Action == "offer")
		if err != nil {
			return err
		}
		other := c.other(userID)
		s.live.Publish(ctx, realtime.Event{Type: "call", Data: map[string]any{
			"conv_id": c.ID, "job_id": c.job(), "from": userID, "action": sig.Action,
			"call_id": sig.CallID, "sdp": sig.SDP, "candidate": sig.ICE,
		}}, other)
		if sig.Action == "offer" && !s.live.Online(ctx, other) {
			return s.callNote(ctx, userID, c)
		}
		return nil
	}
	return apperr.BadRequest("unknown_message", "unknown message type")
}

// callNote asks someone without the app open to open it for a call.
func (s *Service) callNote(ctx context.Context, callerID string, c *Conversation) error {
	names, err := s.users.Names(ctx, []string{callerID})
	if err != nil {
		return err
	}
	who := names[callerID]
	if who == "" {
		who = "Someone"
	}
	body := who + " is calling you about a job. Open the app to answer."
	if c.Direct {
		body = who + " is calling you. Open the app to answer."
	}
	err = s.notify.Enqueue(ctx, notify.Message{
		UserID: c.other(callerID), JobID: c.job(), Type: noteCall, Title: "Incoming call",
		Body: body, GroupKey: "call:" + c.ID,
	})
	if err != nil {
		return fmt.Errorf("call notification: %w", err)
	}
	return nil
}
