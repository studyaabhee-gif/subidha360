package app_test

import (
	"testing"
)

// directChat opens a customer's direct chat with a saved provider.
func (h *harness) directChat(seeker account, providerID string) map[string]any {
	h.t.Helper()
	return h.must(200, "POST", "/v1/me/favorites/"+providerID+"/chat", seeker.access, nil)
}

func TestMessagingASavedProviderDirectly(t *testing.T) {
	h := newHarness(t)
	seeker := h.login()
	provider := h.provider(ktmLat, ktmLng, 5000, plumbing)
	stranger := h.login()

	// Only providers the customer saved can be messaged without a job.
	h.must(403, "POST", "/v1/me/favorites/"+provider.id+"/chat", seeker.access, nil)
	h.must(204, "PUT", "/v1/me/favorites/"+provider.id, seeker.access, nil)

	view := h.directChat(seeker, provider.id)
	conv := view["id"].(string)
	if view["direct"] != true || view["can_send"] != true || view["job_id"] != nil {
		t.Fatalf("direct chat = %v", view)
	}
	if again := h.directChat(seeker, provider.id)["id"]; again != conv {
		t.Fatalf("second start made a new chat: %v and %v", conv, again)
	}
	// The provider cannot start one with the customer.
	h.must(403, "POST", "/v1/me/favorites/"+seeker.id+"/chat", provider.access, nil)
	h.must(404, "GET", "/v1/chats/"+conv, stranger.access, nil)

	h.say(seeker, conv, "Are you free next week for the kitchen tap?")
	h.say(provider, conv, "Yes, Tuesday works")
	if total, byJob := h.unread(seeker); total != 1 || len(byJob) != 0 {
		t.Fatalf("seeker unread = %v %v", total, byJob)
	}
	notes := h.chatNotes(seeker)
	if len(notes) != 1 || notes[0]["job_id"] != nil || notes[0]["group_key"] != "chat:"+conv {
		t.Fatalf("chat notifications = %v", notes)
	}
	rows := h.must(200, "GET", "/v1/chats", provider.access, nil)["items"].([]any)
	if len(rows) != 1 || rows[0].(map[string]any)["direct"] != true {
		t.Fatalf("provider's chats = %v", rows)
	}

	// Removing the provider from the saved list closes the chat.
	h.must(204, "DELETE", "/v1/me/favorites/"+provider.id, seeker.access, nil)
	status, res := h.call("POST", "/v1/chats/"+conv+"/messages", provider.access, map[string]string{"body": "Still there?"})
	if status != 403 || errorCode(res) != "unavailable" {
		t.Fatalf("provider after removal = %d %v", status, res)
	}
	if v := h.must(200, "GET", "/v1/chats/"+conv, seeker.access, nil); v["closed_reason"] != "not_saved" {
		t.Fatalf("seeker after removal = %v", v)
	}
	// Saving again reopens it, with the history kept.
	h.must(204, "PUT", "/v1/me/favorites/"+provider.id, seeker.access, nil)
	h.say(provider, conv, "Still there?")
	if got := len(bodies(h.messages(seeker, conv, ""))); got != 3 {
		t.Fatalf("messages = %d, want 3", got)
	}

	// Blocking closes it and takes the provider off the saved list.
	h.must(200, "PUT", "/v1/chats/"+conv+"/block", seeker.access, nil)
	if rows := h.must(200, "GET", "/v1/me/favorites", seeker.access, nil)["items"].([]any); len(rows) != 0 {
		t.Fatalf("blocked provider still saved: %v", rows)
	}
	h.must(403, "POST", "/v1/chats/"+conv+"/messages", provider.access, map[string]string{"body": "Hello?"})
}

func TestCallingASavedProvider(t *testing.T) {
	h := newHarness(t)
	seeker := h.login()
	provider := h.provider(ktmLat, ktmLng, 5000, plumbing)
	h.must(204, "PUT", "/v1/me/favorites/"+provider.id, seeker.access, nil)
	conv := h.directChat(seeker, provider.id)["id"].(string)

	live := h.connect(seeker)
	live.send(map[string]any{"type": "call", "conv": conv, "data": map[string]any{"action": "offer", "call_id": "c1"}})
	live.sync()
	if h.inboxTypes(provider)["chat.call"] != 1 {
		t.Fatal("offline saved provider not told about the call")
	}
}

func TestPastWorkForBookingAgain(t *testing.T) {
	h := newHarness(t)
	seeker, provider, jobID := h.completedJob()
	if rows := h.must(200, "GET", "/v1/me/past-work", provider.access, nil)["items"].([]any); len(rows) != 0 {
		t.Fatalf("provider's own past work as a customer = %v", rows)
	}
	rows := h.must(200, "GET", "/v1/me/past-work", seeker.access, nil)["items"].([]any)
	if len(rows) != 1 {
		t.Fatalf("past work = %v", rows)
	}
	row := rows[0].(map[string]any)
	if row["provider_id"] != provider.id || row["last_job_id"] != jobID || row["jobs"] != 1.0 {
		t.Fatalf("past work row = %v", row)
	}
}
