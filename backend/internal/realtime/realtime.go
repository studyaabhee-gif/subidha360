// Package realtime keeps one WebSocket open to each signed-in app, so chat
// messages, seen ticks, typing, call set-up and notice of job changes (new
// bids, new jobs nearby, work started) arrive at once instead of on the next
// poll.
//
// Events go through Redis publish/subscribe, so a user connected to one server
// instance still hears about a change made on another. Delivery is best
// effort: the apps reload from the API after reconnecting, so a missed event
// costs a moment of staleness, never data.
package realtime

import (
	"context"
	"crypto/rand"
	"encoding/base64"
	"encoding/json"
	"errors"
	"log/slog"
	"net/http"
	"strconv"
	"sync"
	"time"

	"github.com/coder/websocket"
	"github.com/google/uuid"
	"github.com/redis/go-redis/v9"

	"subidha360/backend/internal/apperr"
	"subidha360/backend/internal/auth"
	"subidha360/backend/internal/platform/httpx"
	"subidha360/backend/internal/user"
)

// Admins addresses every connected admin, for the support inbox.
const Admins = "@admins"

const (
	channel = "subidha360:realtime"
	// A ticket lets the app open a socket without putting its long-lived
	// token in a URL, where proxies might log it.
	ticketTTL = time.Minute
	// viewTTL outlives the app's 25-second heartbeat, which renews it.
	viewTTL       = 75 * time.Second
	pingEvery     = 30 * time.Second
	writeTimeout  = 10 * time.Second
	recheckEvery  = 5 * time.Minute
	readLimit     = 64 << 10
	outboxSize    = 64
	burstWindow   = 5 * time.Second
	burstMessages = 60
)

// Event is something the app should react to.
type Event struct {
	Type string `json:"type"`
	Data any    `json:"data,omitempty"`
}

// Incoming is a message from an app. Conv names the conversation it is about.
type Incoming struct {
	Type string          `json:"type"`
	Conv string          `json:"conv,omitempty"`
	Data json.RawMessage `json:"data,omitempty"`
}

// Handler deals with messages from apps other than the hub's own, such as
// typing and call signals.
type Handler interface {
	HandleClient(ctx context.Context, userID string, in Incoming) error
}

// ViewHandler is told which conversation an app has on screen: when it opens,
// and again with each heartbeat while it stays open.
type ViewHandler interface {
	Viewing(ctx context.Context, userID, conv string)
}

type envelope struct {
	From  string   `json:"from"`
	To    []string `json:"to"`
	Event Event    `json:"event"`
}

type client struct {
	userID string
	out    chan []byte
	once   sync.Once
	done   chan struct{}
}

func (c *client) close() { c.once.Do(func() { close(c.done) }) }

type Hub struct {
	rdb      *redis.Client
	users    *user.Repo
	id       string
	origins  []string
	handler  Handler
	mu       sync.Mutex
	clients  map[string]map[*client]struct{}
	shutdown chan struct{}
}

// New builds a hub. origins are the web page hosts allowed to connect, such
// as "subidha360.com"; apps on phones send no origin and are always allowed.
func New(rdb *redis.Client, users *user.Repo, origins []string) *Hub {
	return &Hub{
		rdb: rdb, users: users, id: uuid.NewString(), origins: origins,
		clients: map[string]map[*client]struct{}{}, shutdown: make(chan struct{}),
	}
}

// SetHandler sets who receives app messages the hub does not handle itself.
func (h *Hub) SetHandler(handler Handler) { h.handler = handler }

// Publish sends an event to every connection of the given users. Admins
// addresses all admins.
func (h *Hub) Publish(ctx context.Context, ev Event, to ...string) {
	if len(to) == 0 {
		return
	}
	h.deliver(to, ev)
	raw, err := json.Marshal(envelope{From: h.id, To: to, Event: ev})
	if err != nil {
		slog.Error("encode realtime event", "type", ev.Type, "err", err)
		return
	}
	if err := h.rdb.Publish(ctx, channel, raw).Err(); err != nil {
		slog.Warn("publish realtime event", "type", ev.Type, "err", err)
	}
}

// Run passes on events published by other server instances, until ctx ends.
func (h *Hub) Run(ctx context.Context) {
	sub := h.rdb.Subscribe(ctx, channel)
	defer sub.Close()
	msgs := sub.Channel()
	for {
		select {
		case <-ctx.Done():
			return
		case msg, ok := <-msgs:
			if !ok {
				return
			}
			var env envelope
			if err := json.Unmarshal([]byte(msg.Payload), &env); err != nil || env.From == h.id {
				continue
			}
			h.deliver(env.To, env.Event)
		}
	}
}

// Close ends every connection, for server shutdown.
func (h *Hub) Close() {
	h.mu.Lock()
	defer h.mu.Unlock()
	select {
	case <-h.shutdown:
	default:
		close(h.shutdown)
	}
}

func (h *Hub) deliver(to []string, ev Event) {
	raw, err := json.Marshal(ev)
	if err != nil {
		return
	}
	h.mu.Lock()
	defer h.mu.Unlock()
	for _, id := range to {
		for c := range h.clients[id] {
			select {
			case c.out <- raw:
			default:
				// A connection this far behind is broken; the app reconnects
				// and reloads.
				c.close()
			}
		}
	}
}

func (h *Hub) add(key string, c *client) {
	h.mu.Lock()
	defer h.mu.Unlock()
	if h.clients[key] == nil {
		h.clients[key] = map[*client]struct{}{}
	}
	h.clients[key][c] = struct{}{}
}

func (h *Hub) remove(key string, c *client) {
	h.mu.Lock()
	defer h.mu.Unlock()
	delete(h.clients[key], c)
	if len(h.clients[key]) == 0 {
		delete(h.clients, key)
	}
}

// Connected reports whether a user has an open connection to this instance.
func (h *Hub) Connected(userID string) bool {
	h.mu.Lock()
	defer h.mu.Unlock()
	return len(h.clients[userID]) > 0
}

func viewKey(userID string) string { return "rt:view:" + userID }

// IsViewing reports whether a user has a conversation open on screen right
// now, so a notification about it would only be noise.
func (h *Hub) IsViewing(ctx context.Context, userID, conv string) bool {
	v, err := h.rdb.Get(ctx, viewKey(userID)).Result()
	return err == nil && v == conv
}

func (h *Hub) setViewing(ctx context.Context, userID, conv string) {
	var err error
	if conv == "" {
		err = h.rdb.Del(ctx, viewKey(userID)).Err()
	} else {
		err = h.rdb.Set(ctx, viewKey(userID), conv, viewTTL).Err()
	}
	if err != nil {
		slog.Warn("set viewing", "err", err)
	}
}

func onlineKey(userID string) string { return "rt:online:" + userID }

// Online reports whether a user has the app open on any server instance.
func (h *Hub) Online(ctx context.Context, userID string) bool {
	n, err := h.rdb.Exists(ctx, onlineKey(userID)).Result()
	return err == nil && n > 0
}

func (h *Hub) markOnline(ctx context.Context, userID string) {
	_, err := h.rdb.SetArgs(ctx, onlineKey(userID), 1, redis.SetArgs{TTL: viewTTL, Get: true}).Result()
	if errors.Is(err, redis.Nil) {
		// Nothing was there before: the user just came online.
		h.announce(ctx, userID, true)
		return
	}
	if err != nil {
		slog.Warn("mark online", "err", err)
	}
}

// markOffline clears presence once this instance holds no connection for the
// user. Connections elsewhere renew it on their next heartbeat.
func (h *Hub) markOffline(userID string) {
	if h.Connected(userID) {
		return
	}
	ctx := context.Background()
	if n, err := h.rdb.Del(ctx, onlineKey(userID)).Result(); err == nil && n > 0 {
		h.announce(ctx, userID, false)
	}
}

func (h *Hub) viewing(ctx context.Context, userID, conv string) {
	if v, ok := h.handler.(ViewHandler); ok {
		v.Viewing(ctx, userID, conv)
	}
}

func watchKey(userID string) string { return "rt:watch:" + userID }

// Watch asks for "presence" events about target to reach watcher for the
// next minute or so. Apps renew it with each heartbeat while a chat is open.
func (h *Hub) Watch(ctx context.Context, watcher, target string) {
	key := watchKey(target)
	until := time.Now().Add(viewTTL)
	pipe := h.rdb.Pipeline()
	pipe.ZAdd(ctx, key, redis.Z{Score: float64(until.UnixMilli()), Member: watcher})
	pipe.Expire(ctx, key, viewTTL)
	if _, err := pipe.Exec(ctx); err != nil {
		slog.Warn("watch presence", "err", err)
	}
}

// PresenceEvent tells an app whether someone is online.
func PresenceEvent(userID string, online bool) Event {
	return Event{Type: "presence", Data: map[string]any{"user_id": userID, "online": online}}
}

// announce tells everyone watching a user that they came online or left.
func (h *Hub) announce(ctx context.Context, userID string, online bool) {
	key := watchKey(userID)
	now := strconv.FormatInt(time.Now().UnixMilli(), 10)
	h.rdb.ZRemRangeByScore(ctx, key, "-inf", now)
	watchers, err := h.rdb.ZRange(ctx, key, 0, -1).Result()
	if err != nil || len(watchers) == 0 {
		return
	}
	h.Publish(ctx, PresenceEvent(userID, online), watchers...)
}

func ticketKey(t string) string { return "rt:ticket:" + t }

// Routes registers the ticket and socket endpoints.
func (h *Hub) Routes(mux *http.ServeMux, a *auth.Service) {
	mux.Handle("POST /v1/realtime/ticket", a.Require(h.handleTicket))
	mux.HandleFunc("GET /v1/realtime", h.handleSocket)
}

func (h *Hub) handleTicket(w http.ResponseWriter, r *http.Request) {
	buf := make([]byte, 24)
	rand.Read(buf)
	t := base64.RawURLEncoding.EncodeToString(buf)
	if err := h.rdb.Set(r.Context(), ticketKey(t), auth.UserID(r.Context()), ticketTTL).Err(); err != nil {
		httpx.Error(w, err)
		return
	}
	httpx.JSON(w, http.StatusOK, map[string]string{"ticket": t})
}

func (h *Hub) handleSocket(w http.ResponseWriter, r *http.Request) {
	t := r.URL.Query().Get("ticket")
	userID, err := h.rdb.GetDel(r.Context(), ticketKey(t)).Result()
	if t == "" || errors.Is(err, redis.Nil) {
		httpx.Error(w, apperr.New(http.StatusUnauthorized, "invalid_ticket", "ask for a new connection ticket"))
		return
	}
	if err != nil {
		httpx.Error(w, err)
		return
	}
	u, err := h.users.Get(r.Context(), userID)
	if err != nil {
		httpx.Error(w, err)
		return
	}
	conn, err := websocket.Accept(w, r, &websocket.AcceptOptions{OriginPatterns: h.origins})
	if err != nil {
		return // Accept has already answered.
	}
	conn.SetReadLimit(readLimit)
	// The request context ends when the handler returns; the connection
	// outlives nothing but itself.
	ctx, cancel := context.WithCancel(context.WithoutCancel(r.Context()))
	defer cancel()

	c := &client{userID: userID, out: make(chan []byte, outboxSize), done: make(chan struct{})}
	h.add(userID, c)
	h.markOnline(ctx, userID)
	defer h.markOffline(userID)
	defer h.remove(userID, c)
	if u.IsAdmin {
		h.add(Admins, c)
		defer h.remove(Admins, c)
	}
	defer h.setViewing(context.Background(), userID, "")

	go h.writeLoop(ctx, conn, c)
	go func() {
		select {
		case <-c.done:
		case <-h.shutdown:
		case <-ctx.Done():
		}
		cancel()
	}()
	h.send(c, Event{Type: "ready"})
	h.readLoop(ctx, conn, c)
	c.close()
	conn.Close(websocket.StatusNormalClosure, "")
}

func (h *Hub) send(c *client, ev Event) {
	raw, err := json.Marshal(ev)
	if err != nil {
		return
	}
	select {
	case c.out <- raw:
	default:
		c.close()
	}
}

func (h *Hub) writeLoop(ctx context.Context, conn *websocket.Conn, c *client) {
	ping := time.NewTicker(pingEvery)
	defer ping.Stop()
	recheck := time.NewTicker(recheckEvery)
	defer recheck.Stop()
	for {
		select {
		case <-ctx.Done():
			return
		case raw := <-c.out:
			wctx, cancel := context.WithTimeout(ctx, writeTimeout)
			err := conn.Write(wctx, websocket.MessageText, raw)
			cancel()
			if err != nil {
				c.close()
				return
			}
		case <-ping.C:
			pctx, cancel := context.WithTimeout(ctx, writeTimeout)
			err := conn.Ping(pctx)
			cancel()
			if err != nil {
				c.close()
				return
			}
		case <-recheck.C:
			// A suspended account loses its open connection too.
			if u, err := h.users.Get(ctx, c.userID); err == nil && u.Suspension != nil {
				c.close()
				return
			}
		}
	}
}

func (h *Hub) readLoop(ctx context.Context, conn *websocket.Conn, c *client) {
	windowStart, count := time.Now(), 0
	for {
		_, data, err := conn.Read(ctx)
		if err != nil {
			return
		}
		if now := time.Now(); now.Sub(windowStart) > burstWindow {
			windowStart, count = now, 0
		}
		if count++; count > burstMessages {
			continue // Flooding; drop until the window passes.
		}
		var in Incoming
		if json.Unmarshal(data, &in) != nil {
			continue
		}
		switch in.Type {
		case "ping":
			h.send(c, Event{Type: "pong"})
			h.markOnline(ctx, c.userID)
			if in.Conv != "" {
				h.setViewing(ctx, c.userID, in.Conv)
				h.viewing(ctx, c.userID, in.Conv)
			}
		case "view":
			h.setViewing(ctx, c.userID, in.Conv)
			if in.Conv != "" {
				h.viewing(ctx, c.userID, in.Conv)
			}
		default:
			if h.handler == nil {
				continue
			}
			if err := h.handler.HandleClient(ctx, c.userID, in); err != nil {
				code := "error"
				var e *apperr.Error
				if errors.As(err, &e) {
					code = e.Code
				} else {
					slog.Error("realtime message", "type", in.Type, "err", err)
				}
				h.send(c, Event{Type: "error", Data: map[string]string{"code": code, "for": in.Type, "conv": in.Conv}})
			}
		}
	}
}
