package chat

import (
	"context"
	"encoding/json"
	"fmt"
	"log/slog"
	"slices"
	"strconv"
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

// Viewing keeps the "Online" label in an open chat up to date. While someone
// has a chat on screen they hear at once when the other person opens or
// closes the app, and the current state with every heartbeat, which also
// covers a phone that dropped off without saying goodbye. A closed or
// blocked chat shows nothing.
func (s *Service) Viewing(ctx context.Context, userID, convID string) {
	c, err := s.allowed(ctx, userID, convID, false)
	if err != nil {
		return
	}
	other := c.other(userID)
	s.live.Watch(ctx, userID, other)
	s.live.Publish(ctx, realtime.PresenceEvent(other, s.live.Online(ctx, other)), userID)
}

// Call signals. The two apps set up the call between themselves; the server
// only passes these on, so it never hears the call. "ready" asks the caller to
// send the offer again, for a phone that was closed when the call started, and
// "reoffer" is that offer, which reaches the other phone as an ordinary offer
// without ringing it again.
// "cancel" is the caller giving up before anyone answered.
// "camera" says one side turned its camera on or off during a call.
var callActions = []string{"offer", "answer", "ice", "ringing", "end", "decline", "busy", "ready", "reoffer", "cancel", "camera"}

// RingFor is how long a call rings. The apps give up after the same time.
const RingFor = 45 * time.Second

type callSignal struct {
	Action string          `json:"action"`
	CallID string          `json:"call_id"`
	SDP    json.RawMessage `json:"sdp,omitempty"`
	ICE    json.RawMessage `json:"candidate,omitempty"`
	// Video marks an offer for a video call.
	Video bool `json:"video,omitempty"`
	// Camera is whether the sender's camera is on, for "camera".
	Camera bool `json:"camera,omitempty"`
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
		if err := json.Unmarshal(in.Data, &sig); err != nil {
			return apperr.BadRequest("invalid_call", "the call signal is not valid")
		}
		return s.relayCall(ctx, userID, in.Conv, sig)
	}
	return apperr.BadRequest("unknown_message", "unknown message type")
}

// relayCall passes a call signal to the other person in the chat, and rings
// their phone for a new call.
func (s *Service) relayCall(ctx context.Context, userID, convID string, sig callSignal) error {
	if !slices.Contains(callActions, sig.Action) || sig.CallID == "" || len(sig.CallID) > 64 {
		return apperr.BadRequest("invalid_call", "the call signal is not valid")
	}
	// Starting a call always checks afresh, so a new block applies at once.
	c, err := s.allowed(ctx, userID, convID, sig.Action == "offer")
	if err != nil {
		return err
	}
	other := c.other(userID)
	action := sig.Action
	switch action {
	case "cancel":
		// Apps from before "cancel" existed know it as "end".
		action = "end"
	case "reoffer":
		action = "offer"
	}
	s.live.Publish(ctx, realtime.Event{Type: "call", Data: map[string]any{
		"conv_id": c.ID, "job_id": c.job(), "from": userID, "action": action,
		"call_id": sig.CallID, "sdp": sig.SDP, "candidate": sig.ICE,
		"video": sig.Video, "camera": sig.Camera,
	}}, other)

	switch sig.Action {
	case "offer":
		who, err := s.callerName(ctx, userID)
		if err != nil {
			return err
		}
		// Always, not only when the app is closed: an app in the background
		// is still connected but cannot ring on its own.
		title, body := "Incoming call", who+" is calling you."
		data := s.ringData("call.ring", sig.CallID, c, who)
		if sig.Video {
			title, body = "Incoming video call", who+" is video calling you."
			data["video"] = "1"
		}
		s.ring(ctx, other, notify.Ring{Title: title, Body: body, Data: data, TTL: RingFor})
		if !s.live.Online(ctx, other) {
			return s.callNote(ctx, other, who, c)
		}
	case "cancel":
		who, err := s.callerName(ctx, userID)
		if err != nil {
			return err
		}
		s.ring(ctx, other, notify.Ring{
			Title: "Missed call", Body: "You missed a call from " + who + ".",
			Data: s.ringData("call.cancel", sig.CallID, c, who), TTL: RingFor,
		})
	}
	return nil
}

func (s *Service) callerName(ctx context.Context, callerID string) (string, error) {
	names, err := s.users.Names(ctx, []string{callerID})
	if err != nil {
		return "", err
	}
	if who := names[callerID]; who != "" {
		return who, nil
	}
	return "Someone", nil
}

func (s *Service) ringData(kind, callID string, c *Conversation, who string) map[string]string {
	data := map[string]string{
		"type": kind, "call_id": callID, "conv_id": c.ID, "caller": who,
		// Lets the phone ignore a ring that reached it too late.
		"sent_at": strconv.FormatInt(s.now().UnixMilli(), 10),
	}
	if j := c.job(); j != "" {
		data["job_id"] = j
	}
	return data
}

// ring sends a call push without holding up the caller's connection.
func (s *Service) ring(ctx context.Context, userID string, r notify.Ring) {
	ctx = context.WithoutCancel(ctx)
	go func() {
		ctx, cancel := context.WithTimeout(ctx, 15*time.Second)
		defer cancel()
		if err := s.notify.SendRing(ctx, userID, r); err != nil {
			slog.Warn("call push", "user", userID, "err", err)
		}
	}()
}

// callNote leaves a note in the inbox of someone who did not have the app
// open. The ring push is what reaches their phone.
func (s *Service) callNote(ctx context.Context, calleeID, who string, c *Conversation) error {
	body := who + " called you about a job."
	if c.Direct {
		body = who + " called you."
	}
	err := s.notify.Record(ctx, notify.Message{
		UserID: calleeID, JobID: c.job(), Type: noteCall, Title: "Incoming call",
		Body: body, GroupKey: "call:" + c.ID,
	})
	if err != nil {
		return fmt.Errorf("call notification: %w", err)
	}
	return nil
}
