package app_test

import (
	"context"
	"encoding/json"
	"slices"
	"strings"
	"testing"
	"time"

	"go.mongodb.org/mongo-driver/v2/bson"

	"subidha360/backend/internal/platform/mongodb"
)

const day = 24 * time.Hour

// sweep runs the police report and selfie checks as if it were now+after.
func (h *harness) sweep(after time.Duration) {
	h.t.Helper()
	if err := h.app.Providers.Sweep(context.Background(), time.Now().UTC().Add(after)); err != nil {
		h.t.Fatal(err)
	}
}

func (h *harness) me(a account) map[string]any {
	h.t.Helper()
	return h.must(200, "GET", "/v1/me", a.access, nil)
}

func (h *harness) policeChecked(id string, viewer account) bool {
	h.t.Helper()
	return h.must(200, "GET", "/v1/providers/"+id, viewer.access, nil)["profile"].(map[string]any)["police_checked"] == true
}

// listed reports whether an admin people filter includes someone.
func (h *harness) listed(admin account, filter, id string) bool {
	h.t.Helper()
	for _, row := range items(h.must(200, "GET", "/v1/admin/users?filter="+filter, admin.access, nil)) {
		if row["id"] == id {
			return true
		}
	}
	return false
}

func (h *harness) attention(admin account, key string) float64 {
	h.t.Helper()
	return h.must(200, "GET", "/v1/admin/overview", admin.access, nil)["attention"].(map[string]any)[key].(float64)
}

func TestPoliceReportBadgeLastsAYear(t *testing.T) {
	h := newHarness(t)
	admin := h.admin()
	viewer := h.login()
	p := h.unverifiedProvider(ktmLat, ktmLng, 2000, plumbing)
	h.sendCheck(p, identityDetails)
	h.must(200, "POST", "/v1/admin/users/"+p.id+"/verification", admin.access, map[string]any{"approve": true, "checklist": allChecks})

	// A police report has its own check: sending one keeps the identity badge.
	h.upload(p, "/v1/me/documents?kind=police_clearance", pdfBytes, 201)
	if !h.isVerified(p.id, viewer) || h.checkStatus(p) != "APPROVED" {
		t.Fatal("a police report reset the identity check")
	}
	if police := h.me(p)["police_check"].(map[string]any); police["status"] != "PENDING" {
		t.Fatalf("police check after upload = %v", police)
	}
	if h.policeChecked(p.id, viewer) {
		t.Fatal("badge shown before an admin saw the report")
	}
	if !h.listed(admin, "police", p.id) || h.attention(admin, "police_checks") != 1 {
		t.Fatal("waiting report missing from the admin queue")
	}

	decide := func(want int, body map[string]any) map[string]any {
		t.Helper()
		return h.must(want, "POST", "/v1/admin/users/"+p.id+"/police-check", admin.access, body)
	}
	date := func(d time.Duration) string { return time.Now().Add(d).Format("2006-01-02") }
	cases := []struct {
		body map[string]any
		code string
	}{
		{map[string]any{"approve": true, "issued_on": "15/03/2026"}, "invalid_issued_on"},
		{map[string]any{"approve": true, "issued_on": date(3 * day)}, "invalid_issued_on"},
		{map[string]any{"approve": true, "issued_on": date(-400 * day)}, "report_too_old"},
		{map[string]any{"approve": false}, "reason_required"},
	}
	for _, c := range cases {
		if got := errorCode(decide(400, c.body)); got != c.code {
			t.Fatalf("decide %v = %s, want %s", c.body, got, c.code)
		}
	}

	// Approved with a date 340 days ago, so it runs out in under a month.
	issued := date(-340 * day)
	detail := decide(200, map[string]any{"approve": true, "issued_on": issued})
	if police := detail["police_check"].(map[string]any); police["status"] != "APPROVED" || police["issued_on"] != issued {
		t.Fatalf("approved police check = %v", police)
	}
	if !h.policeChecked(p.id, viewer) {
		t.Fatal("no badge after approval")
	}
	if n := h.inboxTypes(p)["provider.police"]; n != 1 {
		t.Fatalf("approval messages = %d", n)
	}

	// One reminder before it runs out, however often the sweep runs.
	h.sweep(0)
	h.sweep(time.Hour)
	if n := h.inboxTypes(p)["provider.police"]; n != 2 {
		t.Fatalf("messages after reminder = %d, want 2", n)
	}

	// A renewal waits for an admin while the old approval still counts, and
	// a refused renewal leaves it in place too.
	h.upload(p, "/v1/me/documents?kind=police_clearance", pngBytes, 201)
	if !h.policeChecked(p.id, viewer) {
		t.Fatal("renewing dropped the badge early")
	}
	decide(200, map[string]any{"approve": false, "reason": "The report is cut off."})
	police := h.me(p)["police_check"].(map[string]any)
	if police["status"] != "REJECTED" || police["reason"] != "The report is cut off." || !h.policeChecked(p.id, viewer) {
		t.Fatalf("after a refused renewal: %v, badge %v", police, h.policeChecked(p.id, viewer))
	}

	// Once the year is up the provider is told, once.
	h.sweep(30 * day)
	h.sweep(31 * day)
	if n := h.inboxTypes(p)["provider.police"]; n != 4 {
		t.Fatalf("messages after expiry = %d, want 4 (approval, reminder, refusal, expiry)", n)
	}

	// Removing the report removes the badge with it.
	for _, d := range h.mustList(p, "/v1/me/documents") {
		if d["kind"] == "police_clearance" {
			h.must(204, "DELETE", "/v1/me/documents/"+d["id"].(string), p.access, nil)
		}
	}
	if _, ok := h.me(p)["police_check"]; ok || h.policeChecked(p.id, viewer) {
		t.Fatal("police check survived deleting the report")
	}
	if !h.isVerified(p.id, viewer) {
		t.Fatal("deleting the police report removed the identity badge")
	}
}

func (h *harness) mustList(a account, path string) []map[string]any {
	h.t.Helper()
	status, body, _ := h.raw("GET", path, a.access, nil)
	if status != 200 {
		h.t.Fatalf("GET %s = %d %s", path, status, body)
	}
	var rows []map[string]any
	if err := json.Unmarshal(body, &rows); err != nil {
		h.t.Fatal(err)
	}
	return rows
}

func (h *harness) selfie(a account) map[string]any {
	h.t.Helper()
	s, _ := h.me(a)["selfie_check"].(map[string]any)
	return s
}

func TestSelfieRecheck(t *testing.T) {
	h := newHarness(t)
	admin := h.admin()
	seeker := h.login()
	p := h.unverifiedProvider(ktmLat, ktmLng, 2000, plumbing)
	h.sendCheck(p, identityDetails)
	h.must(200, "POST", "/v1/admin/users/"+p.id+"/verification", admin.access, map[string]any{"approve": true, "checklist": allChecks})

	// Nothing is asked before it is due.
	status, body := h.call("POST", "/v1/me/selfie-check", p.access, nil)
	if status != 400 && status != 409 {
		t.Fatalf("empty selfie = %d %s", status, body)
	}
	if code := errorCode(h.upload(p, "/v1/me/selfie-check", pngBytes, 409)); code != "selfie_not_needed" {
		t.Fatalf("unasked selfie = %s", code)
	}

	// The first check is planned three to four months after approval, and
	// the provider is not told when.
	h.sweep(0)
	var u struct {
		Selfie struct {
			NextAt time.Time `bson:"next_at"`
		} `bson:"selfie_check"`
	}
	if err := h.db.Collection(mongodb.Users).FindOne(context.Background(), bson.M{"_id": p.id}).Decode(&u); err != nil {
		t.Fatal(err)
	}
	wait := time.Until(u.Selfie.NextAt)
	if wait < 89*day || wait > 121*day {
		t.Fatalf("first selfie check in %v", wait)
	}
	if _, told := h.selfie(p)["next_at"]; told {
		t.Fatal("the provider can see when the next check is")
	}
	h.sweep(80 * day)
	if h.selfie(p)["status"] != "" {
		t.Fatalf("asked early: %v", h.selfie(p))
	}

	// Asked, reminded once, then paused.
	jobID := h.createJob(seeker, ktmLat, ktmLng, plumbing)
	h.sweep(121 * day)
	if s := h.selfie(p); s["status"] != "ASKED" || s["due_by"] == nil {
		t.Fatalf("selfie check after it is due = %v", s)
	}
	h.sweep(126*day + 12*time.Hour)
	h.sweep(127 * day)
	if n := h.inboxTypes(p)["provider.selfie"]; n != 2 {
		t.Fatalf("selfie messages before the deadline = %d, want 2", n)
	}
	if !h.isVerified(p.id, seeker) {
		t.Fatal("badge paused before the deadline")
	}
	h.sweep(129 * day)
	if h.isVerified(p.id, seeker) || h.selfie(p)["paused"] != true {
		t.Fatalf("badge still on after the deadline: %v", h.selfie(p))
	}
	status, body = h.call("POST", "/v1/jobs/"+jobID+"/bids", p.access, map[string]int64{"amount_paisa": 50000})
	if status != 403 || errorCode(body) != "selfie_required" {
		t.Fatalf("bid while paused = %d %s", status, body)
	}

	// Only a photo will do, and the admin sees it waiting.
	h.upload(p, "/v1/me/selfie-check", pdfBytes, 400)
	h.upload(p, "/v1/me/selfie-check", pngBytes, 200)
	if h.selfie(p)["status"] != "PENDING" || !h.listed(admin, "selfies", p.id) || h.attention(admin, "selfie_checks") != 1 {
		t.Fatalf("sent selfie not waiting for an admin: %v", h.selfie(p))
	}
	for _, d := range h.mustList(p, "/v1/me/documents") {
		if d["kind"] == "selfie_check" {
			if code := errorCode(h.must(409, "DELETE", "/v1/me/documents/"+d["id"].(string), p.access, nil)); code != "document_locked" {
				t.Fatalf("delete sent selfie = %s", code)
			}
		}
	}

	// A refusal needs a reason, keeps the badge paused and asks again.
	decide := func(want int, body map[string]any) map[string]any {
		t.Helper()
		return h.must(want, "POST", "/v1/admin/users/"+p.id+"/selfie-check", admin.access, body)
	}
	decide(400, map[string]any{"approve": false})
	decide(200, map[string]any{"approve": false, "reason": "The photo is too dark."})
	if s := h.selfie(p); s["status"] != "REJECTED" || s["reason"] != "The photo is too dark." || h.isVerified(p.id, seeker) {
		t.Fatalf("after refusal: %v", s)
	}
	decide(409, map[string]any{"approve": true})

	// A new selfie that passes gives the badge back and plans the next one.
	h.upload(p, "/v1/me/selfie-check", pngBytes, 200)
	decide(200, map[string]any{"approve": true})
	if s := h.selfie(p); s["status"] != "" || s["paused"] == true || s["last_passed_at"] == nil || !h.isVerified(p.id, seeker) {
		t.Fatalf("after approval: %v, verified %v", s, h.isVerified(p.id, seeker))
	}
	h.must(201, "POST", "/v1/jobs/"+jobID+"/bids", p.access, map[string]int64{"amount_paisa": 50000})
	if n := h.inboxTypes(p)["provider.selfie"]; n != 5 {
		t.Fatalf("selfie messages = %d, want 5 (asked, reminder, paused, refused, confirmed)", n)
	}
}

// finishedJobFor runs a job for this customer with a new provider.
func (h *harness) finishedJobFor(seeker account) (provider account, jobID string) {
	h.t.Helper()
	provider = h.provider(ktmLat, ktmLng, 2000, plumbing)
	h.topUp(seeker, 50000)
	jobID = h.createJob(seeker, ktmLat, ktmLng, plumbing)
	h.must(200, "POST", "/v1/jobs/"+jobID+"/bids/"+h.bid(provider, jobID, 50000)+"/accept", seeker.access, nil)
	h.startWork(seeker, provider, jobID)
	h.must(200, "POST", "/v1/jobs/"+jobID+"/confirm", provider.access, nil)
	h.must(200, "POST", "/v1/jobs/"+jobID+"/confirm", seeker.access, nil)
	return provider, jobID
}

func (h *harness) customerFlags(admin account, seeker account) []map[string]any {
	h.t.Helper()
	out := []map[string]any{}
	for _, f := range h.must(200, "GET", "/v1/admin/users/"+seeker.id, admin.access, nil)["flags"].([]any) {
		if f := f.(map[string]any); f["reason"] == "customer_ratings" {
			out = append(out, f)
		}
	}
	return out
}

func TestProvidersRateCustomersPrivately(t *testing.T) {
	h := newHarness(t)
	admin := h.admin()

	// Not before the job is over.
	seeker, provider, jobID := h.startedJob()
	rate := func(a account, job string, want int, body map[string]any) map[string]any {
		t.Helper()
		return h.must(want, "POST", "/v1/jobs/"+job+"/customer-rating", a.access, body)
	}
	if code := errorCode(rate(provider, jobID, 409, map[string]any{"rating": 5})); code != "cannot_rate_yet" {
		t.Fatalf("rating a job in progress = %s", code)
	}
	h.must(200, "POST", "/v1/jobs/"+jobID+"/confirm", provider.access, nil)
	h.must(200, "POST", "/v1/jobs/"+jobID+"/confirm", seeker.access, nil)

	// Only the job's provider can rate, with known problems only.
	rate(seeker, jobID, 404, map[string]any{"rating": 5})
	rate(h.login(), jobID, 404, map[string]any{"rating": 5})
	rate(provider, jobID, 400, map[string]any{"rating": 0})
	rate(provider, jobID, 400, map[string]any{"rating": 3, "tags": []string{"smelly"}})
	rate(provider, jobID, 400, map[string]any{"rating": 3, "note": strings.Repeat("x", 301)})
	h.must(404, "GET", "/v1/jobs/"+jobID+"/customer-rating", provider.access, nil)

	got := rate(provider, jobID, 201, map[string]any{"rating": 2, "tags": []string{"rude", "rude"}, "note": "Shouted at me"})
	if got["rating"].(float64) != 2 || len(got["tags"].([]any)) != 1 {
		t.Fatalf("rating = %v", got)
	}
	if code := errorCode(rate(provider, jobID, 409, map[string]any{"rating": 4})); code != "already_rated" {
		t.Fatalf("second rating = %s", code)
	}
	if mine := h.must(200, "GET", "/v1/jobs/"+jobID+"/customer-rating", provider.access, nil); mine["note"] != "Shouted at me" {
		t.Fatalf("own rating = %v", mine)
	}
	// The customer cannot read it.
	h.must(404, "GET", "/v1/jobs/"+jobID+"/customer-rating", seeker.access, nil)
	for _, k := range []string{"customer_rating", "customer_ratings"} {
		if _, ok := h.me(seeker)[k]; ok {
			t.Fatalf("customer sees %s", k)
		}
	}

	// One provider's bad day is not a pattern, and a good rating is no problem.
	if n := len(h.customerFlags(admin, seeker)); n != 0 {
		t.Fatalf("flags after one problem = %d", n)
	}
	second, secondJob := h.finishedJobFor(seeker)
	rate(second, secondJob, 201, map[string]any{"rating": 5})
	if n := len(h.customerFlags(admin, seeker)); n != 0 {
		t.Fatalf("flags after a good rating = %d", n)
	}

	// A second provider with a problem is.
	third, thirdJob := h.finishedJobFor(seeker)
	rate(third, thirdJob, 201, map[string]any{"rating": 1, "tags": []string{"no_show"}})
	flags := h.customerFlags(admin, seeker)
	if len(flags) != 1 || !strings.Contains(flags[0]["details"].(string), "2 different providers") {
		t.Fatalf("flags after two problems = %v", flags)
	}
	ratings := h.must(200, "GET", "/v1/admin/users/"+seeker.id, admin.access, nil)["customer_ratings"].([]any)
	if len(ratings) != 3 || ratings[0].(map[string]any)["provider"].(map[string]any)["id"] != third.id {
		t.Fatalf("admin ratings = %v", ratings)
	}

	// Feeling unsafe is flagged the first time.
	other, otherProvider, otherJob := h.completedJob()
	rate(otherProvider, otherJob, 201, map[string]any{"rating": 4, "tags": []string{"unsafe"}})
	flags = h.customerFlags(admin, other)
	if len(flags) != 1 || !strings.Contains(flags[0]["details"].(string), "felt unsafe") {
		t.Fatalf("unsafe flag = %v", flags)
	}
	if !slices.ContainsFunc(items(h.must(200, "GET", "/v1/admin/flags", admin.access, nil)), func(f map[string]any) bool {
		return f["reported_id"] == other.id
	}) {
		t.Fatal("unsafe flag missing from the flags queue")
	}
}
