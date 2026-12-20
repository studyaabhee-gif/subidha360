package app_test

import (
	"context"
	"encoding/json"
	"fmt"
	"strings"
	"sync"
	"testing"
	"time"

	"github.com/coder/websocket"
	"github.com/google/uuid"
	"go.mongodb.org/mongo-driver/v2/bson"

	"subidha360/backend/internal/app"
	"subidha360/backend/internal/chat"
	"subidha360/backend/internal/notify"
	"subidha360/backend/internal/platform/mongodb"
)

// chat opens the conversation between a job's customer and a provider.
func (h *harness) chat(a account, jobID, providerID string) map[string]any {
	h.t.Helper()
	return h.must(200, "POST", "/v1/jobs/"+jobID+"/chat", a.access, map[string]string{"provider_id": providerID})
}

func (h *harness) chatID(a account, jobID, providerID string) string {
	h.t.Helper()
	return h.chat(a, jobID, providerID)["id"].(string)
}

func (h *harness) say(a account, conv, body string) map[string]any {
	h.t.Helper()
	return h.must(201, "POST", "/v1/chats/"+conv+"/messages", a.access, map[string]any{"body": body})
}

// sayInJob sends a text in the job's assigned chat.
func (h *harness) sayInJob(a account, jobID, body string) map[string]any {
	h.t.Helper()
	return h.say(a, h.chatID(a, jobID, ""), body)
}

func (h *harness) messages(a account, conv, before string) map[string]any {
	h.t.Helper()
	path := "/v1/chats/" + conv + "/messages"
	if before != "" {
		path += "?before=" + before
	}
	return h.must(200, "GET", path, a.access, nil)
}

func bodies(page map[string]any) []string {
	var out []string
	for _, m := range page["messages"].([]any) {
		out = append(out, m.(map[string]any)["body"].(string))
	}
	return out
}

func (h *harness) unread(a account) (float64, map[string]any) {
	h.t.Helper()
	m := h.must(200, "GET", "/v1/chats/unread", a.access, nil)
	return m["total"].(float64), m["jobs"].(map[string]any)
}

func (h *harness) chatNotes(a account) []map[string]any {
	h.t.Helper()
	var out []map[string]any
	for _, it := range h.must(200, "GET", "/v1/notifications", a.access, nil)["items"].([]any) {
		if n := it.(map[string]any); n["type"] == "chat.message" {
			out = append(out, n)
		}
	}
	return out
}

func TestChatBetweenParties(t *testing.T) {
	h := newHarness(t)
	seeker, provider, jobID := h.startedJob()
	stranger := h.login()

	conv := h.chatID(seeker, jobID, "")
	if again := h.chatID(provider, jobID, ""); again != conv {
		t.Fatalf("provider opened %s, customer %s", again, conv)
	}
	h.say(seeker, conv, "Gate code is 4412")
	h.say(provider, conv, "On my way")

	page := h.messages(provider, conv, "")
	if got := bodies(page); len(got) != 2 || got[0] != "Gate code is 4412" || page["has_more"] != false {
		t.Fatalf("messages = %v", got)
	}
	if len(h.chatNotes(provider)) != 1 || len(h.chatNotes(seeker)) != 1 {
		t.Fatal("recipients not notified")
	}

	// The provider's reply is unread for the customer until they open the chat.
	if total, jobs := h.unread(seeker); total != 1 || jobs[jobID] != 1.0 {
		t.Fatalf("unread = %v %v", total, jobs)
	}
	h.must(204, "POST", "/v1/chats/"+conv+"/read", seeker.access, nil)
	if total, _ := h.unread(seeker); total != 0 {
		t.Fatalf("unread after reading = %v", total)
	}
	view := h.must(200, "GET", "/v1/chats/"+conv, provider.access, nil)
	if view["other_read_at"] == nil || view["can_send"] != true || view["role"] != "provider" {
		t.Fatalf("provider's view = %v", view)
	}
	list := items(h.must(200, "GET", "/v1/chats", seeker.access, nil))
	if len(list) != 1 || list[0]["other"].(map[string]any)["id"] != provider.id ||
		list[0]["last_message"].(map[string]any)["text"] != "On my way" {
		t.Fatalf("chat list = %v", list)
	}

	h.must(404, "GET", "/v1/chats/"+conv+"/messages", stranger.access, nil)
	h.must(404, "POST", "/v1/chats/"+conv+"/messages", stranger.access, map[string]string{"body": "Hello"})
	h.must(404, "POST", "/v1/jobs/"+jobID+"/chat", stranger.access, map[string]string{})
	h.must(400, "POST", "/v1/chats/"+conv+"/messages", seeker.access, map[string]string{"body": "   "})

	// A retried send with the same client ID is stored once.
	send := map[string]string{"body": "Bring a ladder", "client_id": "abc-1"}
	first := h.must(201, "POST", "/v1/chats/"+conv+"/messages", seeker.access, send)
	second := h.must(201, "POST", "/v1/chats/"+conv+"/messages", seeker.access, send)
	if first["id"] != second["id"] || len(bodies(h.messages(seeker, conv, ""))) != 3 {
		t.Fatal("retried send was stored twice")
	}
}

func TestChatBeforeAProviderIsChosen(t *testing.T) {
	h := newHarness(t)
	seeker := h.login()
	chosen := h.provider(ktmLat, ktmLng, 5000, 1)
	other := h.provider(ktmLat, ktmLng, 5000, 1)
	outsider := h.provider(27.9, 85.9, 1000, 1)
	h.topUp(seeker, 500000)
	jobID := h.createJob(seeker, ktmLat, ktmLng, 1)

	// Providers offered the job can ask questions; the customer can ask each.
	asked := h.chatID(chosen, jobID, "")
	h.say(chosen, asked, "Is the tap leaking at the base or the spout?")
	if again := h.chatID(seeker, jobID, chosen.id); again != asked {
		t.Fatal("customer reached a different chat with the same provider")
	}
	h.say(seeker, asked, "At the base")
	withOther := h.chatID(seeker, jobID, other.id)
	if withOther == asked {
		t.Fatal("two providers share one chat")
	}
	h.say(seeker, withOther, "Can you come today?")
	h.must(400, "POST", "/v1/jobs/"+jobID+"/chat", seeker.access, map[string]string{})
	h.must(404, "POST", "/v1/jobs/"+jobID+"/chat", outsider.access, map[string]string{})

	bidID := h.bid(chosen, jobID, 100000)
	h.bid(other, jobID, 120000)
	h.must(200, "POST", "/v1/jobs/"+jobID+"/bids/"+bidID+"/accept", seeker.access, nil)

	// Once someone is chosen, the other chats close but stay readable.
	view := h.must(200, "GET", "/v1/chats/"+withOther, other.access, nil)
	if view["can_send"] != false || view["closed_reason"] != "other_provider" {
		t.Fatalf("losing provider's view = %v", view)
	}
	h.must(409, "POST", "/v1/chats/"+withOther+"/messages", other.access, map[string]string{"body": "Still free?"})
	h.messages(other, withOther, "")
	h.say(chosen, asked, "Coming at 10")
	if h.chatID(seeker, jobID, "") != asked {
		t.Fatal("the assigned chat is not the customer's default")
	}
}

func TestChatClosesWithTheJob(t *testing.T) {
	h := newHarness(t)
	seeker, provider, jobID := h.startedJob()
	conv := h.chatID(seeker, jobID, "")
	h.say(seeker, conv, "Thanks for coming")
	h.must(200, "POST", "/v1/jobs/"+jobID+"/confirm", provider.access, nil)
	h.must(200, "POST", "/v1/jobs/"+jobID+"/confirm", seeker.access, nil)

	h.must(409, "POST", "/v1/chats/"+conv+"/messages", seeker.access, map[string]string{"body": "Thanks"})
	if got := bodies(h.messages(seeker, conv, "")); len(got) != 1 {
		t.Fatalf("history after the job = %v", got)
	}
}

func TestLongChatsLoadInPages(t *testing.T) {
	h := newHarness(t)
	seeker, provider, jobID := h.startedJob()
	conv := h.chatID(seeker, jobID, "")

	// Written straight to the database: sending 230 through the API is slow.
	start := time.Now().Add(-time.Hour)
	rows := make([]any, 230)
	for i := range rows {
		rows[i] = bson.M{
			"_id": uuid.NewString(), "conv_id": conv, "job_id": jobID, "sender_id": provider.id,
			"kind": "text", "body": fmt.Sprintf("message %03d", i), "created_at": start.Add(time.Duration(i) * time.Second),
		}
	}
	if _, err := h.db.Collection(mongodb.Messages).InsertMany(context.Background(), rows); err != nil {
		t.Fatal(err)
	}

	var all []string
	before := ""
	for pages := 0; ; pages++ {
		page := h.messages(seeker, conv, before)
		got := bodies(page)
		all = append(got, all...)
		if page["has_more"] != true {
			break
		}
		if pages > 10 {
			t.Fatal("paging never ended")
		}
		before = page["messages"].([]any)[0].(map[string]any)["id"].(string)
	}
	if len(all) != 230 || all[0] != "message 000" || all[229] != "message 229" {
		t.Fatalf("loaded %d messages, from %q to %q", len(all), all[0], all[len(all)-1])
	}
}

func TestChatHidesContactDetails(t *testing.T) {
	h := newHarness(t)
	admin := h.admin()
	seeker, provider, jobID := h.startedJob()
	conv := h.chatID(provider, jobID, "")

	m := h.say(provider, conv, "Call me on 9841234567 or write to ram@example.com")
	if m["body"] != "Call me on •••••• or write to ••••••" || m["masked"] != true {
		t.Fatalf("sent = %v", m)
	}
	if got := bodies(h.messages(seeker, conv, "")); got[0] != m["body"] {
		t.Fatalf("customer sees %q", got[0])
	}
	d := h.must(200, "GET", "/v1/admin/jobs/"+jobID, admin.access, nil)
	row := d["messages"].([]any)[0].(map[string]any)
	if row["original"] != "Call me on 9841234567 or write to ram@example.com" || len(d["chats"].([]any)) != 1 {
		t.Fatalf("admin sees = %v", row)
	}
	flags := items(h.must(200, "GET", "/v1/admin/flags?status=OPEN", admin.access, nil))
	if len(flags) != 1 || flags[0]["reason"] != "contact_shared" {
		t.Fatalf("flags = %v", flags)
	}
}

func TestEditAndDeleteForFiveMinutes(t *testing.T) {
	h := newHarness(t)
	admin := h.admin()
	seeker, provider, jobID := h.startedJob()
	conv := h.chatID(seeker, jobID, "")
	path := "/v1/chats/" + conv + "/messages/"

	m := h.say(seeker, conv, "Come at 10")
	id := m["id"].(string)
	edited := h.must(200, "PATCH", path+id, seeker.access, map[string]string{"body": "Come at 11"})
	if edited["body"] != "Come at 11" || edited["edited_at"] == nil {
		t.Fatalf("edited = %v", edited)
	}
	h.must(403, "PATCH", path+id, provider.access, map[string]string{"body": "Hacked"})
	h.must(403, "DELETE", path+id, provider.access, nil)

	gone := h.must(200, "DELETE", path+id, seeker.access, nil)
	if gone["body"] != "" || gone["deleted_at"] == nil {
		t.Fatalf("deleted = %v", gone)
	}
	h.must(409, "PATCH", path+id, seeker.access, map[string]string{"body": "Back"})

	old := h.say(seeker, conv, "Too late to change")
	_, err := h.db.Collection(mongodb.Messages).UpdateOne(context.Background(), bson.M{"_id": old["id"]},
		bson.M{"$set": bson.M{"created_at": time.Now().Add(-6 * time.Minute)}})
	if err != nil {
		t.Fatal(err)
	}
	status, res := h.call("PATCH", path+old["id"].(string), seeker.access, map[string]string{"body": "Changed"})
	if status != 409 || errorCode(res) != "edit_window_passed" {
		t.Fatalf("late edit = %d %v", status, res)
	}

	// Admins still see what it said before.
	d := h.must(200, "GET", "/v1/admin/jobs/"+jobID, admin.access, nil)
	var history []any
	for _, row := range d["messages"].([]any) {
		if row := row.(map[string]any); row["id"] == id {
			history, _ = row["history"].([]any)
		}
	}
	if len(history) != 2 || history[0].(map[string]any)["body"] != "Come at 10" || history[1].(map[string]any)["body"] != "Come at 11" {
		t.Fatalf("history = %v", history)
	}
}

// Enough of a WAV file for content sniffing.
var wavBytes = append([]byte("RIFF\x24\x00\x00\x00WAVEfmt "), make([]byte, 64)...)

func TestChatPhotosVoiceAndLocation(t *testing.T) {
	h := newHarness(t)
	seeker, provider, jobID := h.startedJob()
	stranger := h.login()
	conv := h.chatID(seeker, jobID, "")
	files := "/v1/chats/" + conv + "/files"

	status, body, _ := h.raw("POST", files+"?kind=photo", seeker.access, pngBytes)
	if status != 201 {
		t.Fatalf("photo upload = %d %s", status, body)
	}
	var photo map[string]any
	json.Unmarshal(body, &photo)
	sent := h.must(201, "POST", "/v1/chats/"+conv+"/messages", seeker.access, map[string]any{
		"kind": "photo", "attachment_id": photo["id"], "body": "This pipe",
	})
	if sent["attachment"].(map[string]any)["type"] != "image/png" {
		t.Fatalf("photo message = %v", sent)
	}
	// An upload is used once.
	h.must(400, "POST", "/v1/chats/"+conv+"/messages", seeker.access, map[string]any{"kind": "photo", "attachment_id": photo["id"]})
	if status, _, hdr := h.raw("GET", files+"/"+photo["id"].(string), provider.access, nil); status != 200 || hdr.Get("Content-Type") != "image/png" {
		t.Fatalf("provider download = %d %s", status, hdr.Get("Content-Type"))
	}
	if status, _, _ := h.raw("GET", files+"/"+photo["id"].(string), stranger.access, nil); status != 404 {
		t.Fatalf("stranger download = %d", status)
	}
	if status, _, _ := h.raw("POST", files+"?kind=photo", seeker.access, []byte("<script>")); status != 400 {
		t.Fatalf("non-image upload = %d", status)
	}

	if status, _, _ := h.raw("POST", files+"?kind=voice", provider.access, wavBytes); status != 400 {
		t.Fatalf("voice without a length = %d", status)
	}
	status, body, _ = h.raw("POST", files+"?kind=voice&duration_ms=3200", provider.access, wavBytes)
	if status != 201 {
		t.Fatalf("voice upload = %d %s", status, body)
	}
	var voice map[string]any
	json.Unmarshal(body, &voice)
	// A voice note cannot pass as a photo.
	h.must(400, "POST", "/v1/chats/"+conv+"/messages", provider.access, map[string]any{"kind": "photo", "attachment_id": voice["id"]})

	h.must(201, "POST", "/v1/chats/"+conv+"/messages", provider.access, map[string]any{
		"kind": "location", "location": map[string]float64{"lat": ktmLat, "lng": ktmLng},
	})
	h.must(400, "POST", "/v1/chats/"+conv+"/messages", provider.access, map[string]any{
		"kind": "location", "location": map[string]float64{"lat": 120, "lng": 0},
	})
	h.must(201, "POST", "/v1/chats/"+conv+"/messages", seeker.access, map[string]any{
		"kind": "call", "call": map[string]any{"duration_s": 0, "outcome": "missed"},
	})
	page := h.messages(provider, conv, "")
	kinds := []string{}
	for _, m := range page["messages"].([]any) {
		kinds = append(kinds, m.(map[string]any)["kind"].(string))
	}
	if strings.Join(kinds, ",") != "photo,location,call" {
		t.Fatalf("kinds = %v", kinds)
	}
}

func TestBlockingStopsChatAndJobs(t *testing.T) {
	h := newHarness(t)
	seeker, provider, jobID := h.startedJob()
	conv := h.chatID(seeker, jobID, "")
	h.say(provider, conv, "Hello")

	view := h.must(200, "PUT", "/v1/chats/"+conv+"/block", seeker.access, nil)
	if view["blocked"] != true || view["closed_reason"] != "blocked_by_you" {
		t.Fatalf("after blocking = %v", view)
	}
	status, res := h.call("POST", "/v1/chats/"+conv+"/messages", provider.access, map[string]string{"body": "Hi?"})
	if status != 403 || errorCode(res) != "unavailable" {
		t.Fatalf("blocked provider sends = %d %v", status, res)
	}
	h.must(403, "POST", "/v1/chats/"+conv+"/messages", seeker.access, map[string]string{"body": "Hi"})

	// The blocked provider is no longer offered the customer's jobs.
	next := h.createJob(seeker, ktmLat, ktmLng, plumbing)
	if h.eligible(next)[provider.id] {
		t.Fatal("blocked provider was offered a new job")
	}

	h.must(200, "DELETE", "/v1/chats/"+conv+"/block", seeker.access, nil)
	h.say(provider, conv, "Thanks for unblocking")
	if !h.eligible(h.createJob(seeker, ktmLat, ktmLng, plumbing))[provider.id] {
		t.Fatal("unblocked provider is still left out")
	}
}

func TestBlockingWithdrawsOpenJobs(t *testing.T) {
	h := newHarness(t)
	seeker := h.login()
	provider := h.provider(ktmLat, ktmLng, 5000, 1)
	jobID := h.createJob(seeker, ktmLat, ktmLng, 1)
	conv := h.chatID(provider, jobID, "")
	h.say(provider, conv, "Pay me in cash?")

	h.must(200, "PUT", "/v1/chats/"+conv+"/block", seeker.access, nil)
	if h.eligible(jobID)[provider.id] {
		t.Fatal("blocked provider still sees the open job")
	}
	h.must(404, "GET", "/v1/jobs/"+jobID, provider.access, nil)
}

func TestMutedChatsStayQuiet(t *testing.T) {
	h := newHarness(t)
	seeker, provider, jobID := h.startedJob()
	conv := h.chatID(seeker, jobID, "")

	if v := h.must(200, "PUT", "/v1/chats/"+conv+"/mute", seeker.access, nil); v["muted"] != true {
		t.Fatalf("muted = %v", v)
	}
	h.say(provider, conv, "Quiet one")
	if len(h.chatNotes(seeker)) != 0 {
		t.Fatal("a muted chat sent a notification")
	}
	if total, _ := h.unread(seeker); total != 1 {
		t.Fatal("muting hid the unread count")
	}
	h.must(200, "DELETE", "/v1/chats/"+conv+"/mute", seeker.access, nil)
	h.say(provider, conv, "Loud one")
	if len(h.chatNotes(seeker)) != 1 {
		t.Fatal("unmuting did not bring notifications back")
	}
}

func TestChatNotificationsGroupTogether(t *testing.T) {
	h := newHarness(t)
	seeker, provider, jobID := h.startedJob()
	h.must(200, "PUT", "/v1/me", provider.access, map[string]string{"display_name": "Ram Thapa"})
	conv := h.chatID(seeker, jobID, "")

	for _, text := range []string{"Leaving now", "Traffic is bad", "Five minutes away"} {
		h.say(provider, conv, text)
	}
	notes := h.chatNotes(seeker)
	if len(notes) != 1 || notes[0]["count"] != 3.0 || notes[0]["title"] != "Ram Thapa" ||
		notes[0]["body"] != "3 new messages. Latest: Five minutes away" {
		t.Fatalf("notifications = %v", notes)
	}

	// Opening the chat reads them; the next message starts a new one.
	h.must(204, "POST", "/v1/chats/"+conv+"/read", seeker.access, nil)
	if notes := h.chatNotes(seeker); notes[0]["read_at"] == nil {
		t.Fatalf("chat notification still unread after reading the chat: %v", notes)
	}
	h.say(provider, conv, "Here")
	if notes := h.chatNotes(seeker); len(notes) != 2 || notes[0]["body"] != "Here" {
		t.Fatalf("after reading = %v", notes)
	}
}

func TestReportingAMessage(t *testing.T) {
	h := newHarness(t)
	admin := h.admin()
	seeker, provider, jobID := h.startedJob()
	conv := h.chatID(seeker, jobID, "")
	rude := h.say(provider, conv, "Pay me outside the app or I leave")
	mine := h.say(seeker, conv, "No thanks")
	report := "/v1/chats/" + conv + "/messages/"

	h.must(201, "POST", report+rude["id"].(string)+"/report", seeker.access, map[string]string{"reason": "asked_cash"})
	h.must(409, "POST", report+rude["id"].(string)+"/report", seeker.access, map[string]string{"reason": "asked_cash"})
	h.must(400, "POST", report+mine["id"].(string)+"/report", seeker.access, map[string]string{"reason": "rude"})

	found := false
	for _, f := range items(h.must(200, "GET", "/v1/admin/flags?status=OPEN", admin.access, nil)) {
		if f["reason"] == "asked_cash" && strings.Contains(f["details"].(string), "Pay me outside the app") {
			found = true
		}
	}
	if !found {
		t.Fatal("the report did not reach admins with the message")
	}
}

type fakeTranslator struct {
	mu    sync.Mutex
	calls int
}

func (*fakeTranslator) Enabled() bool { return true }

func (f *fakeTranslator) Translate(_ context.Context, text, to string) (string, error) {
	f.mu.Lock()
	defer f.mu.Unlock()
	f.calls++
	return "[" + to + "] " + text, nil
}

func TestTranslation(t *testing.T) {
	off := newHarness(t)
	seeker, _, jobID := off.startedJob()
	conv := off.chatID(seeker, jobID, "")
	m := off.say(seeker, conv, "नमस्ते")
	if s := off.must(200, "GET", "/v1/chats/settings", seeker.access, nil); s["translation"] != false || len(s["ice_servers"].([]any)) == 0 {
		t.Fatalf("settings = %v", s)
	}
	status, res := off.call("POST", "/v1/chats/"+conv+"/messages/"+m["id"].(string)+"/translate", seeker.access, map[string]string{"to": "en"})
	if status != 503 || errorCode(res) != "translation_unavailable" {
		t.Fatalf("translation while off = %d %v", status, res)
	}

	fake := &fakeTranslator{}
	h := newHarness(t, func(d *app.Deps) { d.Translator = fake })
	seeker, provider, jobID := h.startedJob()
	conv = h.chatID(seeker, jobID, "")
	m = h.say(seeker, conv, "नमस्ते")
	path := "/v1/chats/" + conv + "/messages/" + m["id"].(string) + "/translate"
	for range 2 {
		if got := h.must(200, "POST", path, provider.access, map[string]string{"to": "en"}); got["text"] != "[en] नमस्ते" {
			t.Fatalf("translation = %v", got)
		}
	}
	if fake.calls != 1 {
		t.Fatalf("translated %d times; repeats should be remembered", fake.calls)
	}
	h.must(400, "POST", path, provider.access, map[string]string{"to": "fr"})
}

// socket is a live connection, as the app opens one.
type socket struct {
	t      *testing.T
	conn   *websocket.Conn
	events chan map[string]any
}

func (h *harness) connect(a account) *socket {
	h.t.Helper()
	ticket := h.must(200, "POST", "/v1/realtime/ticket", a.access, nil)["ticket"].(string)
	url := "ws" + strings.TrimPrefix(h.srv.URL, "http") + "/v1/realtime?ticket=" + ticket
	ctx, cancel := context.WithTimeout(context.Background(), 10*time.Second)
	defer cancel()
	conn, _, err := websocket.Dial(ctx, url, nil)
	if err != nil {
		h.t.Fatal(err)
	}
	s := &socket{t: h.t, conn: conn, events: make(chan map[string]any, 100)}
	h.t.Cleanup(func() { conn.CloseNow() })
	go func() {
		for {
			_, data, err := conn.Read(context.Background())
			if err != nil {
				close(s.events)
				return
			}
			var ev map[string]any
			json.Unmarshal(data, &ev)
			s.events <- ev
		}
	}()
	s.await("ready")
	// A ticket opens one connection only.
	if _, res, err := websocket.Dial(ctx, url, nil); err == nil || res == nil || res.StatusCode != 401 {
		h.t.Fatalf("reused ticket = %v", err)
	}
	return s
}

func (s *socket) send(v any) {
	s.t.Helper()
	data, _ := json.Marshal(v)
	if err := s.conn.Write(context.Background(), websocket.MessageText, data); err != nil {
		s.t.Fatal(err)
	}
}

// await returns the next event of the given type, skipping others.
func (s *socket) await(kind string) map[string]any {
	s.t.Helper()
	timeout := time.After(10 * time.Second)
	for {
		select {
		case ev, ok := <-s.events:
			if !ok {
				s.t.Fatalf("connection closed waiting for %s", kind)
			}
			if ev["type"] == kind {
				return ev
			}
		case <-timeout:
			s.t.Fatalf("no %s event", kind)
		}
	}
}

// sync waits until everything sent so far has been handled.
func (s *socket) sync() {
	s.t.Helper()
	s.send(map[string]string{"type": "ping"})
	s.await("pong")
}

func TestLiveChat(t *testing.T) {
	h := newHarness(t)
	seeker, provider, jobID := h.startedJob()
	stranger := h.login()
	conv := h.chatID(seeker, jobID, "")
	seekerLive, providerLive, strangerLive := h.connect(seeker), h.connect(provider), h.connect(stranger)

	h.say(provider, conv, "On my way")
	ev := seekerLive.await("chat.message")
	if msg := ev["data"].(map[string]any)["message"].(map[string]any); msg["body"] != "On my way" {
		t.Fatalf("event = %v", ev)
	}

	providerLive.send(map[string]string{"type": "typing", "conv": conv})
	if ev := seekerLive.await("chat.typing"); ev["data"].(map[string]any)["user_id"] != provider.id {
		t.Fatalf("typing = %v", ev)
	}
	strangerLive.send(map[string]string{"type": "typing", "conv": conv})
	if ev := strangerLive.await("error"); ev["data"].(map[string]any)["code"] != "conversation_not_found" {
		t.Fatalf("stranger typing = %v", ev)
	}

	seekerLive.send(map[string]any{"type": "call", "conv": conv, "data": map[string]any{
		"action": "offer", "call_id": "call-1", "sdp": map[string]string{"type": "offer", "sdp": "v=0"},
	}})
	call := providerLive.await("call")["data"].(map[string]any)
	if call["action"] != "offer" || call["from"] != seeker.id || call["sdp"].(map[string]any)["sdp"] != "v=0" {
		t.Fatalf("call = %v", call)
	}

	h.must(204, "POST", "/v1/chats/"+conv+"/read", seeker.access, nil)
	if ev := providerLive.await("chat.read"); ev["data"].(map[string]any)["user_id"] != seeker.id {
		t.Fatalf("read = %v", ev)
	}

	// Someone looking at the chat gets no notification about it.
	before := len(h.chatNotes(seeker))
	seekerLive.send(map[string]string{"type": "view", "conv": conv})
	seekerLive.sync()
	h.say(provider, conv, "Outside now")
	seekerLive.await("chat.message")
	if len(h.chatNotes(seeker)) != before {
		t.Fatal("notified about a chat already on screen")
	}
}

func TestCallingSomeoneOfflineNotifiesThem(t *testing.T) {
	h := newHarness(t)
	seeker, provider, jobID := h.startedJob()
	conv := h.chatID(seeker, jobID, "")
	live := h.connect(seeker)
	live.send(map[string]any{"type": "call", "conv": conv, "data": map[string]any{"action": "offer", "call_id": "c1"}})
	live.sync()
	if h.inboxTypes(provider)["chat.call"] != 1 {
		t.Fatal("offline provider not told about the call")
	}
}

func TestSupportRepliesArriveLive(t *testing.T) {
	h := newHarness(t)
	admin := h.admin()
	person := h.login()
	adminLive, personLive := h.connect(admin), h.connect(person)

	thread := h.must(201, "POST", "/v1/support/threads", person.access, map[string]string{
		"subject": "Refund", "topic": "payment", "body": "Where is my refund?",
	})["thread"].(map[string]any)
	if ev := adminLive.await("support.message"); ev["data"].(map[string]any)["thread_id"] != thread["id"] {
		t.Fatalf("admin event = %v", ev)
	}
	h.must(200, "POST", "/v1/admin/support/"+thread["id"].(string)+"/messages", admin.access, map[string]string{"body": "Sent today"})
	if ev := personLive.await("support.message"); ev["data"].(map[string]any)["thread_id"] != thread["id"] {
		t.Fatalf("person event = %v", ev)
	}
}

// waitPush waits for the call push sent in the background to reach a phone.
func (h *harness) waitPush(token, kind string) notify.Push {
	h.t.Helper()
	deadline := time.Now().Add(5 * time.Second)
	for time.Now().Before(deadline) {
		if got := h.push.to(token, kind); len(got) > 0 {
			return got[0]
		}
		time.Sleep(20 * time.Millisecond)
	}
	h.t.Fatalf("no %s push reached %s", kind, token)
	return notify.Push{}
}

func TestCallRingsAClosedPhone(t *testing.T) {
	h := newHarness(t)
	seeker, provider, jobID := h.startedJob()
	conv := h.chatID(seeker, jobID, "")
	h.device(provider, "provider-phone")
	live := h.connect(seeker)

	live.send(map[string]any{"type": "call", "conv": conv, "data": map[string]any{"action": "offer", "call_id": "c1"}})
	live.sync()
	ring := h.waitPush("provider-phone", "call.ring")
	if !ring.DataOnly || ring.TTL != chat.RingFor {
		t.Errorf("ring must be data only and expire with the call: %+v", ring)
	}
	if ring.Data["call_id"] != "c1" || ring.Data["conv_id"] != conv || ring.Data["caller"] == "" || ring.Data["sent_at"] == "" {
		t.Errorf("ring data = %v", ring.Data)
	}
	if len(h.push.to("provider-phone", "chat.call")) != 0 {
		t.Error("a ringing phone must not also get a plain notification")
	}

	// The caller gives up: the phone stops ringing and shows a missed call.
	live.send(map[string]any{"type": "call", "conv": conv, "data": map[string]any{"action": "cancel", "call_id": "c1"}})
	live.sync()
	if got := h.waitPush("provider-phone", "call.cancel"); got.Data["call_id"] != "c1" {
		t.Errorf("cancel data = %v", got.Data)
	}
}

func TestClosedPhoneCanDeclineACall(t *testing.T) {
	h := newHarness(t)
	seeker, provider, jobID := h.startedJob()
	conv := h.chatID(seeker, jobID, "")
	callerLive := h.connect(seeker)

	h.must(204, "POST", "/v1/chats/"+conv+"/call", provider.access, map[string]string{"action": "ringing", "call_id": "c1"})
	if ev := callerLive.await("call"); ev["data"].(map[string]any)["action"] != "ringing" {
		t.Fatalf("event = %v", ev)
	}
	h.must(204, "POST", "/v1/chats/"+conv+"/call", provider.access, map[string]string{"action": "decline", "call_id": "c1"})
	if ev := callerLive.await("call"); ev["data"].(map[string]any)["action"] != "decline" {
		t.Fatalf("event = %v", ev)
	}
	// Only those two: the rest of a call needs the live connection.
	h.must(400, "POST", "/v1/chats/"+conv+"/call", provider.access, map[string]string{"action": "offer", "call_id": "c1"})
	// And only in a chat the person is part of.
	stranger := h.login()
	h.must(404, "POST", "/v1/chats/"+conv+"/call", stranger.access, map[string]string{"action": "decline", "call_id": "c1"})
}

func TestCancelReachesOlderAppsAsEnd(t *testing.T) {
	h := newHarness(t)
	seeker, provider, jobID := h.startedJob()
	conv := h.chatID(seeker, jobID, "")
	callerLive, calleeLive := h.connect(seeker), h.connect(provider)

	callerLive.send(map[string]any{"type": "call", "conv": conv, "data": map[string]any{"action": "cancel", "call_id": "c1"}})
	if ev := calleeLive.await("call"); ev["data"].(map[string]any)["action"] != "end" {
		t.Fatalf("event = %v", ev)
	}
}

func TestReofferReachesTheOtherPhoneWithoutRinging(t *testing.T) {
	h := newHarness(t)
	seeker, provider, jobID := h.startedJob()
	conv := h.chatID(seeker, jobID, "")
	h.device(provider, "provider-phone")
	callerLive, calleeLive := h.connect(seeker), h.connect(provider)

	calleeLive.send(map[string]any{"type": "call", "conv": conv, "data": map[string]any{"action": "ready", "call_id": "c1"}})
	if ev := callerLive.await("call"); ev["data"].(map[string]any)["action"] != "ready" {
		t.Fatalf("event = %v", ev)
	}
	callerLive.send(map[string]any{"type": "call", "conv": conv, "data": map[string]any{"action": "reoffer", "call_id": "c1"}})
	if ev := calleeLive.await("call"); ev["data"].(map[string]any)["action"] != "offer" {
		t.Fatalf("event = %v", ev)
	}
	time.Sleep(200 * time.Millisecond)
	if n := len(h.push.to("provider-phone", "call.ring")); n != 0 {
		t.Errorf("a re-sent offer rang the phone %d times", n)
	}
}

func TestVideoCalls(t *testing.T) {
	h := newHarness(t)
	seeker, provider, jobID := h.startedJob()
	conv := h.chatID(seeker, jobID, "")
	h.device(provider, "provider-phone")
	seekerLive, providerLive := h.connect(seeker), h.connect(provider)

	// A video call says so to the app and on a closed phone's call screen.
	seekerLive.send(map[string]any{"type": "call", "conv": conv, "data": map[string]any{
		"action": "offer", "call_id": "v1", "video": true, "sdp": map[string]string{"type": "offer", "sdp": "v=0"},
	}})
	if call := providerLive.await("call")["data"].(map[string]any); call["action"] != "offer" || call["video"] != true {
		t.Fatalf("offer = %v", call)
	}
	ring := h.waitPush("provider-phone", "call.ring")
	if ring.Data["video"] != "1" {
		t.Errorf("video ring = %+v", ring)
	}

	// Turning a camera on or off mid-call reaches the other side.
	for _, on := range []bool{false, true} {
		providerLive.send(map[string]any{"type": "call", "conv": conv, "data": map[string]any{
			"action": "camera", "call_id": "v1", "camera": on,
		}})
		if call := seekerLive.await("call")["data"].(map[string]any); call["action"] != "camera" || call["camera"] != on {
			t.Fatalf("camera %v = %v", on, call)
		}
	}

	// The call is logged as a video call.
	m := h.must(201, "POST", "/v1/chats/"+conv+"/messages", seeker.access, map[string]any{
		"kind": "call", "call": map[string]any{"duration_s": 42, "outcome": "answered", "video": true},
	})
	if m["call"].(map[string]any)["video"] != true {
		t.Fatalf("logged call = %v", m)
	}
}
