package app_test

import "testing"

// awaitNote waits for the live "notify" event about a job.
func (s *socket) awaitNote(jobID string) map[string]any {
	s.t.Helper()
	for {
		data := s.await("notify")["data"].(map[string]any)
		if data["job_id"] == jobID {
			if data["type"] == "" || data["type"] == nil {
				s.t.Fatalf("notify event without a type: %v", data)
			}
			return data
		}
	}
}

func TestJobChangesArriveLive(t *testing.T) {
	h := newHarness(t)
	seeker := h.login()
	provider := h.provider(ktmLat, ktmLng, 2000, plumbing)
	stranger := h.login()
	h.topUp(seeker, 100000)
	seekerLive, providerLive, strangerLive := h.connect(seeker), h.connect(provider), h.connect(stranger)

	// A new job reaches the provider's feed at once.
	jobID := h.createJob(seeker, ktmLat, ktmLng, plumbing)
	providerLive.awaitNote(jobID)
	if !feedIDs(h.must(200, "GET", "/v1/jobs/feed", provider.access, nil))[jobID] {
		t.Fatal("told about a job that is not in the feed yet")
	}

	// A bid reaches the seeker, and is there when the app reloads.
	bidID := h.bid(provider, jobID, 50000)
	seekerLive.awaitNote(jobID)
	bids := h.must(200, "GET", "/v1/jobs/"+jobID+"/bids", seeker.access, nil)["items"].([]any)
	if len(bids) != 1 || bids[0].(map[string]any)["id"] != bidID {
		t.Fatalf("bids after the event = %v", bids)
	}

	// Accepting reaches the provider.
	h.must(200, "POST", "/v1/jobs/"+jobID+"/bids/"+bidID+"/accept", seeker.access, nil)
	providerLive.awaitNote(jobID)
	if got := h.jobStatus(provider, jobID); got != "ACCEPTED" {
		t.Fatalf("status after the event = %s", got)
	}

	// Nobody else hears about it.
	strangerLive.sync()
	select {
	case ev := <-strangerLive.events:
		t.Fatalf("stranger got %v", ev)
	default:
	}
}

func TestTakenBookNowJobLeavesOtherFeedsLive(t *testing.T) {
	h := newHarness(t)
	seeker := h.login()
	first := h.provider(ktmLat, ktmLng, 2000, catPlumbing)
	second := h.provider(ktmLat, ktmLng, 2000, catPlumbing)
	h.topUp(seeker, 100000)
	secondLive := h.connect(second)

	_, m := h.bookNow(seeker, "tap-leak")
	jobID := m["id"].(string)
	secondLive.awaitNote(jobID)

	h.must(200, "POST", "/v1/jobs/"+jobID+"/take", first.access, nil)
	for {
		ev := secondLive.await("job.closed")
		if ev["data"].(map[string]any)["job_id"] == jobID {
			break
		}
	}
	if feedIDs(h.must(200, "GET", "/v1/jobs/feed", second.access, nil))[jobID] {
		t.Fatal("told the job closed while it is still in the feed")
	}
}

func TestCancelledOpenJobLeavesFeedsLive(t *testing.T) {
	h := newHarness(t)
	seeker := h.login()
	provider := h.provider(ktmLat, ktmLng, 2000, plumbing)
	providerLive := h.connect(provider)
	jobID := h.createJob(seeker, ktmLat, ktmLng, plumbing)
	providerLive.awaitNote(jobID)

	h.must(200, "POST", "/v1/jobs/"+jobID+"/cancel", seeker.access, map[string]string{"reason": "Fixed it myself"})
	ev := providerLive.await("job.closed")
	if ev["data"].(map[string]any)["job_id"] != jobID {
		t.Fatalf("event = %v", ev)
	}
}
