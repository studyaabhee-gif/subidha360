package app_test

import (
	"context"
	"testing"
	"time"

	"go.mongodb.org/mongo-driver/v2/bson"

	"subidha360/backend/internal/platform/mongodb"
)

func (h *harness) setRecord(a account, set bson.M) {
	h.t.Helper()
	if _, err := h.db.Collection(mongodb.Users).UpdateOne(context.Background(), bson.M{"_id": a.id}, bson.M{"$set": set}); err != nil {
		h.t.Fatal(err)
	}
}

func (h *harness) rank(viewer, p account) any {
	h.t.Helper()
	return h.must(200, "GET", "/v1/providers/"+p.id, viewer.access, nil)["profile"].(map[string]any)["rank"]
}

func TestProviderRanks(t *testing.T) {
	h := newHarness(t)
	seeker := h.login()
	p := h.provider(ktmLat, ktmLng, 2000, plumbing)

	if got := h.rank(seeker, p); got != "new" {
		t.Fatalf("fresh provider rank = %v", got)
	}
	// 5 jobs, 4.4 from 5 reviews.
	h.setRecord(p, bson.M{"jobs_completed": 5, "rating_sum": 22, "rating_count": 5})
	if got := h.rank(seeker, p); got != "trusted" {
		t.Fatalf("steady provider rank = %v", got)
	}
	// 30 jobs, 4.8 from 12 reviews.
	h.setRecord(p, bson.M{"jobs_completed": 30, "rating_sum": 58, "rating_count": 12})
	if got := h.rank(seeker, p); got != "top_rated" {
		t.Fatalf("excellent provider rank = %v", got)
	}
	// Past New with a weak rating: no rank, rather than a warning.
	h.setRecord(p, bson.M{"jobs_completed": 8, "rating_sum": 9, "rating_count": 3})
	if got := h.rank(seeker, p); got != nil {
		t.Fatalf("weak provider rank = %v", got)
	}
	// Without the Verified badge nobody is Trusted.
	h.setRecord(p, bson.M{"jobs_completed": 30, "rating_sum": 58, "rating_count": 12, "is_verified": false})
	if got := h.rank(seeker, p); got != nil {
		t.Fatalf("unverified provider rank = %v", got)
	}

	// The rank is on bids, where the customer chooses.
	h.setRecord(p, bson.M{"is_verified": true})
	jobID := h.createJob(seeker, ktmLat, ktmLng, plumbing)
	h.bid(p, jobID, 40000)
	bids := h.must(200, "GET", "/v1/jobs/"+jobID+"/bids", seeker.access, nil)
	if got := items(bids)[0]["provider"].(map[string]any)["rank"]; got != "top_rated" {
		t.Fatalf("bid rank = %v", got)
	}
}

func (h *harness) savedState(seeker, p account) (string, bool) {
	h.t.Helper()
	for _, row := range h.mustList(seeker, "/v1/me/favorites/status") {
		if row["provider_id"] == p.id {
			return row["state"].(string), row["watching"].(bool)
		}
	}
	h.t.Fatalf("%s not in saved statuses", p.id)
	return "", false
}

func TestTellMeWhenSavedProviderIsFree(t *testing.T) {
	h := newHarness(t)
	seeker, p, jobID := h.startedJob()
	h.must(204, "PUT", "/v1/me/favorites/"+p.id, seeker.access, nil)
	watch := "/v1/me/favorites/" + p.id + "/watch"

	// Working on the customer's own job: busy.
	if state, _ := h.savedState(seeker, p); state != "busy" {
		t.Fatalf("state while working = %s", state)
	}
	h.must(204, "PUT", watch, seeker.access, nil)
	if _, watching := h.savedState(seeker, p); !watching {
		t.Fatal("watch not recorded")
	}
	// Only saved providers can be watched.
	other := h.provider(ktmLat, ktmLng, 2000, plumbing)
	if _, m := h.call("PUT", "/v1/me/favorites/"+other.id+"/watch", seeker.access, nil); errorCode(m) != "not_saved" {
		t.Fatalf("watch unsaved = %v", m)
	}

	// The job ends: the customer hears once.
	h.must(200, "POST", "/v1/jobs/"+jobID+"/confirm", p.access, nil)
	if h.inboxTypes(seeker)["provider.free"] != 0 {
		t.Fatal("told before the job ended")
	}
	h.must(200, "POST", "/v1/jobs/"+jobID+"/confirm", seeker.access, nil)
	if n := h.inboxTypes(seeker)["provider.free"]; n != 1 {
		t.Fatalf("free notices after job = %d", n)
	}
	state, watching := h.savedState(seeker, p)
	if state != "free" || watching {
		t.Fatalf("after job: state %s, watching %v", state, watching)
	}
	// Nothing to wait for while they are free.
	if _, m := h.call("PUT", watch, seeker.access, nil); errorCode(m) != "provider_free" {
		t.Fatalf("watch free provider = %v", m)
	}

	// Offline, then back online.
	h.must(204, "PUT", "/v1/me/online", p.access, map[string]bool{"online": false})
	if state, _ := h.savedState(seeker, p); state != "away" {
		t.Fatalf("state offline = %s", state)
	}
	h.must(204, "PUT", watch, seeker.access, nil)
	h.must(204, "PUT", "/v1/me/online", p.access, map[string]bool{"online": true})
	if n := h.inboxTypes(seeker)["provider.free"]; n != 2 {
		t.Fatalf("free notices after coming online = %d", n)
	}
	// The request was used up: coming online again says nothing more.
	h.must(204, "PUT", "/v1/me/online", p.access, map[string]bool{"online": false})
	h.must(204, "PUT", "/v1/me/online", p.access, map[string]bool{"online": true})
	if n := h.inboxTypes(seeker)["provider.free"]; n != 2 {
		t.Fatalf("free notices after a second return = %d", n)
	}

	// A customer who unsaves the provider is not told.
	h.must(204, "PUT", "/v1/me/online", p.access, map[string]bool{"online": false})
	h.must(204, "PUT", watch, seeker.access, nil)
	h.must(204, "DELETE", "/v1/me/favorites/"+p.id, seeker.access, nil)
	h.must(204, "PUT", "/v1/me/online", p.access, map[string]bool{"online": true})
	if n := h.inboxTypes(seeker)["provider.free"]; n != 2 {
		t.Fatalf("told after unsaving = %d", n)
	}
}

func (h *harness) postRepeats(after time.Duration) {
	h.t.Helper()
	if err := h.app.Repeats.Sweep(context.Background(), time.Now().UTC().Add(after)); err != nil {
		h.t.Fatal(err)
	}
}

// nepalDate is the date in Nepal days from now.
func nepalDate(days int) string {
	return time.Now().In(time.FixedZone("NPT", 5*3600+45*60)).AddDate(0, 0, days).Format(time.DateOnly)
}

func (h *harness) repeatJobs(seeker account) []map[string]any {
	h.t.Helper()
	var out []map[string]any
	for _, j := range items(h.must(200, "GET", "/v1/jobs", seeker.access, nil)) {
		if j["repeat_id"] != nil {
			out = append(out, j)
		}
	}
	return out
}

func TestRegularBookings(t *testing.T) {
	h := newHarness(t)
	seeker, p, jobID := h.completedJob()
	path := "/v1/jobs/" + jobID + "/repeat"
	first := nepalDate(3)
	plan := map[string]any{"every": "weekly", "first_date": first, "slot": "10-12"}

	for _, tc := range []struct {
		body map[string]any
		code string
	}{
		{map[string]any{"every": "daily", "first_date": first, "slot": "10-12"}, "invalid_every"},
		{map[string]any{"every": "weekly", "first_date": first, "slot": "07-09"}, "invalid_schedule"},
		{map[string]any{"every": "weekly", "first_date": nepalDate(0), "slot": "10-12"}, "invalid_first_date"},
		{map[string]any{"every": "weekly", "first_date": nepalDate(61), "slot": "10-12"}, "invalid_first_date"},
	} {
		if _, m := h.call("POST", path, seeker.access, tc.body); errorCode(m) != tc.code {
			t.Fatalf("%v = %v, want %s", tc.body, m, tc.code)
		}
	}
	// Only the customer, and only for finished work.
	h.must(404, "POST", path, p.access, plan)
	open := h.createJob(seeker, ktmLat, ktmLng, plumbing)
	if _, m := h.call("POST", "/v1/jobs/"+open+"/repeat", seeker.access, plan); errorCode(m) != "job_not_completed" {
		t.Fatalf("repeat open job = %v", m)
	}
	h.must(200, "POST", "/v1/jobs/"+open+"/cancel", seeker.access, map[string]string{"reason": "Changed my mind"})

	created := h.must(201, "POST", path, seeker.access, plan)
	planID := created["id"].(string)
	if created["next_date"] != first || created["provider_id"] != p.id {
		t.Fatalf("plan = %v", created)
	}
	if _, m := h.call("POST", path, seeker.access, plan); errorCode(m) != "already_repeating" {
		t.Fatalf("second plan = %v", m)
	}
	if got := h.must(200, "GET", path, seeker.access, nil)["id"]; got != planID {
		t.Fatalf("plan from job = %v", got)
	}
	list := h.mustList(seeker, "/v1/me/repeats")
	if len(list) != 1 || list[0]["provider"].(map[string]any)["id"] != p.id {
		t.Fatalf("plans = %v", list)
	}

	// Nothing is posted until two days before the visit.
	h.postRepeats(0)
	if n := len(h.repeatJobs(seeker)); n != 0 {
		t.Fatalf("posted early: %d", n)
	}
	h.postRepeats(2 * day)
	jobs := h.repeatJobs(seeker)
	if len(jobs) != 1 || jobs[0]["preferred_date"] != first || jobs[0]["preferred_slot"] != "10-12" || jobs[0]["status"] != "BROADCASTING" {
		t.Fatalf("posted jobs = %v", jobs)
	}
	if !feedIDs(h.must(200, "GET", "/v1/jobs/feed", p.access, nil))[jobs[0]["id"].(string)] {
		t.Fatal("usual provider was not asked")
	}
	if h.inboxTypes(seeker)["repeat.posted"] != 1 {
		t.Fatal("customer not told the visit was posted")
	}
	// Running again posts nothing twice; the plan has moved on a week.
	h.postRepeats(2 * day)
	if n := len(h.repeatJobs(seeker)); n != 1 {
		t.Fatalf("posted twice: %d", n)
	}
	got := h.must(200, "GET", path, seeker.access, nil)
	if got["next_date"] != nepalDate(10) || got["posted"].(float64) != 1 {
		t.Fatalf("plan after posting = %v", got)
	}

	// Skipping moves the next visit a further week.
	skipped := h.must(200, "POST", "/v1/me/repeats/"+planID+"/skip", seeker.access, nil)
	if skipped["next_date"] != nepalDate(17) {
		t.Fatalf("after skip = %v", skipped)
	}
	// A paused plan posts nothing.
	h.must(200, "PATCH", "/v1/me/repeats/"+planID, seeker.access, map[string]bool{"paused": true})
	h.postRepeats(16 * day)
	if n := len(h.repeatJobs(seeker)); n != 1 {
		t.Fatalf("paused plan posted: %d", n)
	}
	resumed := h.must(200, "PATCH", "/v1/me/repeats/"+planID, seeker.access, map[string]bool{"paused": false})
	if resumed["paused"] != false || resumed["next_date"] != nepalDate(17) {
		t.Fatalf("resumed = %v", resumed)
	}

	// Someone else can't see or change it.
	h.must(404, "POST", "/v1/me/repeats/"+planID+"/skip", p.access, nil)
	h.must(404, "DELETE", "/v1/me/repeats/"+planID, p.access, nil)
	h.must(204, "DELETE", "/v1/me/repeats/"+planID, seeker.access, nil)
	if n := len(h.mustList(seeker, "/v1/me/repeats")); n != 0 {
		t.Fatalf("plans after stopping = %d", n)
	}
}

func TestRegularBookingWithoutTheUsualProvider(t *testing.T) {
	h := newHarness(t)
	seeker, p, jobID := h.completedJob()
	h.must(201, "POST", "/v1/jobs/"+jobID+"/repeat", seeker.access,
		map[string]any{"every": "monthly", "first_date": nepalDate(3), "slot": "08-10"})
	// The usual provider stopped offering plumbing: the visit is still
	// posted, to everyone else nearby.
	h.must(200, "PUT", "/v1/me/provider-profile", p.access, map[string]any{
		"category_ids": []int{electrical},
		"radius":       map[string]float64{"lat": ktmLat, "lng": ktmLng, "meters": 2000},
	})
	h.postRepeats(2 * day)
	jobs := h.repeatJobs(seeker)
	if len(jobs) != 1 {
		t.Fatalf("posted = %d", len(jobs))
	}
	if feedIDs(h.must(200, "GET", "/v1/jobs/feed", p.access, nil))[jobs[0]["id"].(string)] {
		t.Fatal("asked a provider who no longer offers the service")
	}
}
