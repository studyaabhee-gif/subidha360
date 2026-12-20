package app_test

import (
	"testing"
	"time"
)

func messageIn(page map[string]any, id string) map[string]any {
	for _, m := range page["messages"].([]any) {
		if m := m.(map[string]any); m["id"] == id {
			return m
		}
	}
	return nil
}

func TestRepliesQuoteTheOriginal(t *testing.T) {
	h := newHarness(t)
	seeker, provider, jobID := h.startedJob()
	conv := h.chatID(seeker, jobID, "")
	send := "/v1/chats/" + conv + "/messages"

	asked := h.say(seeker, conv, "Bring a ladder")["id"].(string)
	reply := h.must(201, "POST", send, provider.access, map[string]any{"body": "Will do", "reply_to": asked})
	quote, _ := reply["reply_to"].(map[string]any)
	if quote["id"] != asked || quote["sender_id"] != seeker.id || quote["text"] != "Bring a ladder" || quote["kind"] != "text" {
		t.Fatalf("quote = %v", reply["reply_to"])
	}

	status, res := h.call("POST", send, provider.access, map[string]any{"body": "Hm", "reply_to": "nope"})
	if status != 400 || errorCode(res) != "invalid_reply" {
		t.Fatalf("unknown reply = %d %v", status, res)
	}
	// A message from another chat cannot be quoted.
	other, _, otherJob := h.startedJob()
	elsewhere := h.say(other, h.chatID(other, otherJob, ""), "Secret")["id"].(string)
	status, res = h.call("POST", send, provider.access, map[string]any{"body": "Hm", "reply_to": elsewhere})
	if status != 400 || errorCode(res) != "invalid_reply" {
		t.Fatalf("foreign reply = %d %v", status, res)
	}

	// Contact details stay hidden in the quote too.
	number := h.say(seeker, conv, "Call 9812345678")["id"].(string)
	q := h.must(201, "POST", send, provider.access, map[string]any{"body": "Ok", "reply_to": number})["reply_to"].(map[string]any)
	if q["text"] == "Call 9812345678" {
		t.Fatalf("quote shows the number: %v", q)
	}

	// Edits and deletions reach the quote.
	h.must(200, "PATCH", send+"/"+asked, seeker.access, map[string]string{"body": "Bring a tall ladder"})
	quoted := messageIn(h.messages(seeker, conv, ""), reply["id"].(string))["reply_to"].(map[string]any)
	if quoted["text"] != "Bring a tall ladder" {
		t.Fatalf("after edit = %v", quoted)
	}
	h.must(200, "DELETE", send+"/"+asked, seeker.access, nil)
	quoted = messageIn(h.messages(provider, conv, ""), reply["id"].(string))["reply_to"].(map[string]any)
	if quoted["text"] != "" || quoted["deleted"] != true {
		t.Fatalf("after delete = %v", quoted)
	}
	status, res = h.call("POST", send, provider.access, map[string]any{"body": "Hm", "reply_to": asked})
	if status != 409 || errorCode(res) != "message_deleted" {
		t.Fatalf("reply to deleted = %d %v", status, res)
	}
}

func TestReactions(t *testing.T) {
	h := newHarness(t)
	seeker, provider, jobID := h.startedJob()
	stranger := h.login()
	conv := h.chatID(seeker, jobID, "")
	id := h.say(seeker, conv, "Done for today?")["id"].(string)
	path := "/v1/chats/" + conv + "/messages/" + id + "/reaction"
	seekerLive := h.connect(seeker)

	got := h.must(200, "PUT", path, provider.access, map[string]string{"emoji": "👍"})
	if got["reactions"].(map[string]any)[provider.id] != "👍" {
		t.Fatalf("reaction = %v", got)
	}
	ev := seekerLive.await("chat.updated")["data"].(map[string]any)["message"].(map[string]any)
	if ev["id"] != id || ev["reactions"].(map[string]any)[provider.id] != "👍" {
		t.Fatalf("live = %v", ev)
	}

	// One reaction each: a new one replaces the old.
	h.must(200, "PUT", path, provider.access, map[string]string{"emoji": "🙏"})
	got = h.must(200, "PUT", path, seeker.access, map[string]string{"emoji": "❤️"})
	if r := got["reactions"].(map[string]any); len(r) != 2 || r[provider.id] != "🙏" || r[seeker.id] != "❤️" {
		t.Fatalf("both = %v", r)
	}

	for _, bad := range []string{"🤖", ""} {
		status, res := h.call("PUT", path, provider.access, map[string]string{"emoji": bad})
		if status != 400 || errorCode(res) != "invalid_reaction" {
			t.Fatalf("emoji %q = %d %v", bad, status, res)
		}
	}
	status, res := h.call("PUT", path, stranger.access, map[string]string{"emoji": "👍"})
	if status != 404 || errorCode(res) != "conversation_not_found" {
		t.Fatalf("stranger = %d %v", status, res)
	}

	got = h.must(200, "DELETE", path, provider.access, nil)
	if r := got["reactions"].(map[string]any); len(r) != 1 || r[seeker.id] != "❤️" {
		t.Fatalf("after removing = %v", r)
	}
	// Reactions do not buzz anyone's phone.
	if n := len(h.chatNotes(seeker)); n != 0 {
		t.Fatalf("seeker has %d chat notifications", n)
	}

	// A deleted message loses its reactions and takes no more.
	h.must(200, "DELETE", "/v1/chats/"+conv+"/messages/"+id, seeker.access, nil)
	if m := messageIn(h.messages(seeker, conv, ""), id); m["reactions"] != nil {
		t.Fatalf("deleted message kept reactions: %v", m)
	}
	status, res = h.call("PUT", path, provider.access, map[string]string{"emoji": "👍"})
	if status != 404 || errorCode(res) != "message_not_found" {
		t.Fatalf("react to deleted = %d %v", status, res)
	}

	// A blocked chat takes no reactions.
	other := h.say(provider, conv, "Yes")["id"].(string)
	h.must(200, "PUT", "/v1/chats/"+conv+"/block", seeker.access, nil)
	status, res = h.call("PUT", "/v1/chats/"+conv+"/messages/"+other+"/reaction", provider.access, map[string]string{"emoji": "👍"})
	if status != 403 || errorCode(res) != "unavailable" {
		t.Fatalf("react when blocked = %d %v", status, res)
	}

	if list := h.must(200, "GET", "/v1/chats/settings", seeker.access, nil)["reactions"].([]any); len(list) != 6 {
		t.Fatalf("settings reactions = %v", list)
	}
}

// awaitPresence returns the next presence event about userID.
func (s *socket) awaitPresence(userID string) bool {
	s.t.Helper()
	for {
		data := s.await("presence")["data"].(map[string]any)
		if data["user_id"] == userID {
			return data["online"].(bool)
		}
	}
}

func TestOnlineStatusArrivesLive(t *testing.T) {
	h := newHarness(t)
	seeker, provider, jobID := h.startedJob()
	stranger := h.login()
	conv := h.chatID(seeker, jobID, "")

	seekerLive := h.connect(seeker)
	seekerLive.send(map[string]string{"type": "view", "conv": conv})
	if seekerLive.awaitPresence(provider.id) {
		t.Fatal("provider shown online before opening the app")
	}

	providerLive := h.connect(provider)
	if !seekerLive.awaitPresence(provider.id) {
		t.Fatal("provider coming online did not arrive")
	}
	// Every heartbeat while the chat is open repeats the current state.
	seekerLive.send(map[string]string{"type": "ping", "conv": conv})
	if !seekerLive.awaitPresence(provider.id) {
		t.Fatal("heartbeat presence")
	}

	providerLive.conn.CloseNow()
	if seekerLive.awaitPresence(provider.id) {
		t.Fatal("provider leaving did not arrive")
	}

	// Someone outside the chat learns nothing.
	strangerLive := h.connect(stranger)
	strangerLive.send(map[string]string{"type": "view", "conv": conv})
	strangerLive.sync()
	h.connect(provider)
	seekerLive.awaitPresence(provider.id)
	strangerLive.sync()
	deadline := time.After(200 * time.Millisecond)
	for {
		select {
		case ev := <-strangerLive.events:
			if ev["type"] == "presence" {
				t.Fatalf("stranger heard %v", ev)
			}
		case <-deadline:
			return
		}
	}
}
