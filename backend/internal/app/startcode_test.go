package app_test

import (
	"strings"
	"testing"
)

// startCode is the customer's door code for a hired job.
func (h *harness) startCode(seeker account, jobID string) string {
	h.t.Helper()
	return h.must(200, "GET", "/v1/jobs/"+jobID+"/start-code", seeker.access, nil)["code"].(string)
}

// startWork starts a job the way a provider at the door does: with the code
// the customer gives them.
func (h *harness) startWork(seeker, provider account, jobID string) {
	h.t.Helper()
	h.must(200, "POST", "/v1/jobs/"+jobID+"/start", provider.access,
		map[string]string{"code": h.startCode(seeker, jobID)})
}

func TestProviderNeedsTheCustomersCodeToStart(t *testing.T) {
	h := newHarness(t)
	seeker := h.login()
	provider := h.provider(ktmLat, ktmLng, 2000, plumbing)
	h.topUp(seeker, 50000)
	jobID := h.createJob(seeker, ktmLat, ktmLng, plumbing)

	// No code while the job is still open.
	h.must(409, "GET", "/v1/jobs/"+jobID+"/start-code", seeker.access, nil)
	h.must(200, "POST", "/v1/jobs/"+jobID+"/bids/"+h.bid(provider, jobID, 50000)+"/accept", seeker.access, nil)

	// Before the customer has opened the code, the provider is told to ask.
	status, m := h.call("POST", "/v1/jobs/"+jobID+"/start", provider.access, map[string]string{"code": "0000"})
	if status != 409 || errorCode(m) != "start_code_missing" {
		t.Fatalf("start before any code = %d %v", status, m)
	}

	code := h.startCode(seeker, jobID)
	if len(code) != 4 || strings.Trim(code, "0123456789") != "" {
		t.Fatalf("code = %q", code)
	}
	if again := h.startCode(seeker, jobID); again != code {
		t.Fatalf("code changed between views: %s then %s", code, again)
	}
	// Only the customer can see it, and a job never carries it.
	h.must(404, "GET", "/v1/jobs/"+jobID+"/start-code", provider.access, nil)
	if j := h.must(200, "GET", "/v1/jobs/"+jobID, provider.access, nil); strings.Contains(strings.Join(keys(j), ","), "start_code") {
		t.Fatalf("job shows the code: %v", j)
	}

	wrong := "1234"
	if code == wrong {
		wrong = "4321"
	}
	status, m = h.call("POST", "/v1/jobs/"+jobID+"/start", provider.access, map[string]string{"code": wrong})
	if status != 400 || errorCode(m) != "wrong_start_code" {
		t.Fatalf("wrong code = %d %v", status, m)
	}
	h.must(400, "POST", "/v1/jobs/"+jobID+"/start", provider.access, nil)
	if h.jobStatus(seeker, jobID) != "ACCEPTED" {
		t.Fatal("job started without the code")
	}

	// Too many wrong codes lock it, even for the right one, until the
	// customer makes a new code.
	for i := 0; i < 3; i++ {
		h.call("POST", "/v1/jobs/"+jobID+"/start", provider.access, map[string]string{"code": wrong})
	}
	status, m = h.call("POST", "/v1/jobs/"+jobID+"/start", provider.access, map[string]string{"code": code})
	if status != 429 || errorCode(m) != "start_code_locked" {
		t.Fatalf("after five wrong codes = %d %v", status, m)
	}
	fresh := h.must(200, "POST", "/v1/jobs/"+jobID+"/start-code", seeker.access, nil)["code"].(string)
	h.must(200, "POST", "/v1/jobs/"+jobID+"/start", provider.access, map[string]string{"code": fresh})
	if h.jobStatus(seeker, jobID) != "IN_PROGRESS" {
		t.Fatal("right code did not start the job")
	}
	// Once work has begun there is no code to show.
	h.must(409, "GET", "/v1/jobs/"+jobID+"/start-code", seeker.access, nil)
}

func keys(m map[string]any) []string {
	out := make([]string, 0, len(m))
	for k := range m {
		out = append(out, k)
	}
	return out
}
