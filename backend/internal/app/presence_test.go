package app_test

import "testing"

func TestChatShowsWhenTheOtherPersonIsOnline(t *testing.T) {
	h := newHarness(t)
	seeker, provider, jobID := h.startedJob()
	conv := h.chatID(seeker, jobID, "")

	if v := h.must(200, "GET", "/v1/chats/"+conv, seeker.access, nil); v["other_online"] != false {
		t.Fatalf("before the provider opens the app = %v", v["other_online"])
	}
	live := h.connect(provider)
	live.sync()
	if v := h.must(200, "GET", "/v1/chats/"+conv, seeker.access, nil); v["other_online"] != true {
		t.Fatalf("with the provider's app open = %v", v["other_online"])
	}

	// After a block, neither sees the other come online.
	h.must(200, "PUT", "/v1/chats/"+conv+"/block", seeker.access, nil)
	if v := h.must(200, "GET", "/v1/chats/"+conv, seeker.access, nil); v["other_online"] != false {
		t.Fatalf("after blocking = %v", v["other_online"])
	}
}
