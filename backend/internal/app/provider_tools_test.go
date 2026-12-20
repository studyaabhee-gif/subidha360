package app_test

import (
	"bytes"
	"fmt"
	"net/url"
	"os"
	"strings"
	"testing"
	"time"

	"subidha360/backend/internal/wallet"
)

// createJobAt opens a job wanted at a date and time window.
func (h *harness) createJobAt(a account, category int, at map[string]any) string {
	h.t.Helper()
	body := map[string]any{
		"category_id": category, "description": "Leaking tap", "address": "Baneshwor", "lat": ktmLat, "lng": ktmLng,
	}
	for k, v := range at {
		body[k] = v
	}
	return h.must(201, "POST", "/v1/jobs", a.access, body)["id"].(string)
}

// hire has a new customer hire p for a job at a time, or as soon as possible
// when at is nil.
func (h *harness) hire(p account, at map[string]any) (seeker account, jobID string) {
	h.t.Helper()
	seeker = h.login()
	h.topUp(seeker, 50000)
	jobID = h.createJobAt(seeker, plumbing, at)
	h.must(200, "POST", "/v1/jobs/"+jobID+"/bids/"+h.bid(p, jobID, 50000)+"/accept", seeker.access, nil)
	return seeker, jobID
}

func TestProviderCannotBeBookedTwiceAtOnce(t *testing.T) {
	h := newHarness(t)
	p := h.provider(ktmLat, ktmLng, 2000, plumbing)
	busy := when(3, "10-12")

	// p bids on two jobs at the same time.
	other := h.login()
	h.topUp(other, 50000)
	second := h.createJobAt(other, plumbing, busy)
	bidID := h.bid(p, second, 50000)
	h.hire(p, busy)

	// Once hired for one, the other customer cannot hire them too, and
	// nothing moves.
	status, m := h.call("POST", "/v1/jobs/"+second+"/bids/"+bidID+"/accept", other.access, nil)
	if status != 409 || errorCode(m) != "provider_booked" {
		t.Fatalf("hiring a booked provider = %d %v", status, m)
	}
	if got := h.jobStatus(other, second); got == "ACCEPTED" {
		t.Fatal("the clashing job was booked")
	}
	if got := h.balance(wallet.UserAccount(other.id)); got != 50000 {
		t.Fatalf("customer balance after refused hire = %d", got)
	}

	// p cannot bid on a third job at that time either.
	third := h.createJobAt(h.login(), plumbing, busy)
	if status, m := h.call("POST", "/v1/jobs/"+third+"/bids", p.access, map[string]int64{"amount_paisa": 40000}); status != 409 || errorCode(m) != "time_clash" {
		t.Fatalf("bidding into a booked time = %d %v", status, m)
	}

	// Another window that day, and as-soon-as-possible jobs, are fine.
	h.hire(p, when(3, "14-16"))
	h.hire(p, nil)
	h.hire(p, nil)

	// Moving a hired job onto a taken time is refused; elsewhere is fine.
	mover, moved := h.hire(p, when(4, "10-12"))
	path := "/v1/jobs/" + moved + "/reschedule"
	if status, m := h.call("POST", path, mover.access, busy); status != 409 || errorCode(m) != "provider_booked" {
		t.Fatalf("moving onto a booked time = %d %v", status, m)
	}
	h.must(200, "POST", path, mover.access, when(5, "10-12"))
}

func TestBookNowRespectsTheCalendar(t *testing.T) {
	h := newHarness(t)
	p := h.provider(ktmLat, ktmLng, 2000, catPlumbing, plumbing)
	busy := when(2, "08-10")
	free := h.provider(ktmLat, ktmLng, 2000, catPlumbing)
	h.hire(p, busy)

	seeker := h.login()
	h.topUp(seeker, 100000)
	body := map[string]any{
		"category_id": catPlumbing, "service_id": "tap-leak", "book_now": true,
		"description": "Kitchen tap drips", "address": "Baneshwor", "lat": ktmLat, "lng": ktmLng,
	}
	for k, v := range busy {
		body[k] = v
	}
	jobID := h.must(201, "POST", "/v1/jobs", seeker.access, body)["id"].(string)
	if status, m := h.call("POST", "/v1/jobs/"+jobID+"/take", p.access, nil); status != 409 || errorCode(m) != "time_clash" {
		t.Fatalf("taking a job at a booked time = %d %v", status, m)
	}
	// Someone free takes it.
	h.must(200, "POST", "/v1/jobs/"+jobID+"/take", free.access, nil)
}

func TestProviderCalendar(t *testing.T) {
	h := newHarness(t)
	p := h.provider(ktmLat, ktmLng, 2000, plumbing)
	if rows := h.mustList(p, "/v1/me/calendar"); len(rows) != 0 {
		t.Fatalf("empty calendar has %d rows", len(rows))
	}
	_, later := h.hire(p, when(6, "08-10"))
	_, sooner := h.hire(p, when(2, "16-18"))
	_, asap := h.hire(p, nil)
	// A job only bid on is not booked.
	h.bid(p, h.createJobAt(h.login(), plumbing, when(1, "08-10")), 40000)

	rows := h.mustList(p, "/v1/me/calendar")
	var got []string
	for _, r := range rows {
		got = append(got, r["id"].(string))
	}
	if want := []string{asap, sooner, later}; fmt.Sprint(got) != fmt.Sprint(want) {
		t.Fatalf("calendar order = %v, want %v", got, want)
	}
	if rows[1]["preferred_slot"] != "16-18" || rows[1]["status"] != "ACCEPTED" {
		t.Fatalf("calendar row = %v", rows[1])
	}
	// A customer's calendar is their own, and empty.
	if rows := h.mustList(h.login(), "/v1/me/calendar"); len(rows) != 0 {
		t.Fatalf("customer calendar has %d rows", len(rows))
	}
}

func TestQuoteTemplates(t *testing.T) {
	h := newHarness(t)
	p := h.provider(ktmLat, ktmLng, 2000, plumbing)
	path := "/v1/me/quote-templates"

	tap := h.must(201, "POST", path, p.access, map[string]any{
		"title": "  Tap washer  ", "category_id": plumbing, "amount_paisa": 80000, "parts_included": true, "note": "Washer included",
	})
	if tap["title"] != "Tap washer" || tap["id"] == "" || tap["parts_included"] != true {
		t.Fatalf("saved template = %v", tap)
	}
	visit := h.must(201, "POST", path, p.access, map[string]any{"title": "Visit", "amount_paisa": 50000})
	if _, ok := visit["category_id"]; ok {
		t.Fatalf("an any-service template has a category: %v", visit)
	}
	if rows := h.mustList(p, path); len(rows) != 2 || rows[0]["id"] != visit["id"] {
		t.Fatalf("templates = %v", rows)
	}

	// Editing moves it to the top.
	edited := h.must(200, "PUT", path+"/"+tap["id"].(string), p.access, map[string]any{
		"title": "Tap washer", "category_id": plumbing, "amount_paisa": 90000,
	})
	if edited["amount_paisa"] != 90000.0 || edited["id"] != tap["id"] {
		t.Fatalf("edited = %v", edited)
	}
	if rows := h.mustList(p, path); rows[0]["id"] != tap["id"] || rows[0]["amount_paisa"] != 90000.0 {
		t.Fatalf("after edit = %v", rows)
	}

	for body, code := range map[string]string{
		`{"title":"","amount_paisa":100}`:                                               "invalid_title",
		`{"title":"` + strings.Repeat("x", 41) + `","amount_paisa":100}`:                "invalid_title",
		`{"title":"Free","amount_paisa":0}`:                                             "invalid_amount",
		`{"title":"Huge","amount_paisa":100000001}`:                                     "invalid_amount",
		`{"title":"Odd","amount_paisa":100,"category_id":999}`:                          "invalid_category",
		`{"title":"Long","amount_paisa":100,"note":"` + strings.Repeat("n", 301) + `"}`: "invalid_note",
	} {
		status, out, _ := h.raw("POST", path, p.access, []byte(body))
		if status != 400 || !bytes.Contains(out, []byte(code)) {
			t.Errorf("%s = %d %s", body, status, out)
		}
	}
	h.must(404, "PUT", path+"/nope", p.access, map[string]any{"title": "x", "amount_paisa": 100})

	// Customers have none.
	seeker := h.login()
	if status, m := h.call("POST", path, seeker.access, map[string]any{"title": "x", "amount_paisa": 100}); status < 400 || errorCode(m) != "no_provider_profile" {
		t.Fatalf("customer template = %d %v", status, m)
	}

	// Twenty at most.
	for i := range 18 {
		h.must(201, "POST", path, p.access, map[string]any{"title": fmt.Sprintf("Job %d", i), "amount_paisa": 1000 + i})
	}
	if status, m := h.call("POST", path, p.access, map[string]any{"title": "One more", "amount_paisa": 100}); status != 409 || errorCode(m) != "too_many_templates" {
		t.Fatalf("21st template = %d %v", status, m)
	}

	h.must(204, "DELETE", path+"/"+visit["id"].(string), p.access, nil)
	h.must(404, "DELETE", path+"/"+visit["id"].(string), p.access, nil)
	if rows := h.mustList(p, path); len(rows) != 19 {
		t.Fatalf("after delete %d templates", len(rows))
	}
	// Another provider cannot touch them.
	h.must(404, "DELETE", path+"/"+tap["id"].(string), h.provider(ktmLat, ktmLng, 2000, plumbing).access, nil)
}

func TestEarningsStatement(t *testing.T) {
	h := newHarness(t)
	_, p, _ := h.completedJob()
	month := time.Now().In(time.FixedZone("NPT", 5*3600+45*60)).Format("2006-01")

	h.must(401, "GET", "/v1/me/earnings/statement-link?month="+month, "", nil)
	for _, bad := range []string{"", "2099-01", "2020-01", "2026-1", "latest"} {
		h.must(400, "GET", "/v1/me/earnings/statement-link?month="+bad, p.access, nil)
	}
	link := h.must(200, "GET", "/v1/me/earnings/statement-link?month="+month, p.access, nil)
	path := link["path"].(string)
	if !strings.HasPrefix(path, "/v1/statements/"+month+"?") || link["expires_at"] == nil {
		t.Fatalf("link = %v", link)
	}

	// The link works without a login, so a browser can open it.
	status, pdf, header := h.raw("GET", path, "", nil)
	if status != 200 || header.Get("Content-Type") != "application/pdf" || !bytes.HasPrefix(pdf, []byte("%PDF")) {
		t.Fatalf("statement = %d %s %.20q", status, header.Get("Content-Type"), pdf)
	}
	if !strings.Contains(header.Get("Content-Disposition"), "subidha360-earnings-"+month+".pdf") {
		t.Fatalf("disposition = %s", header.Get("Content-Disposition"))
	}
	if out := os.Getenv("STATEMENT_OUT"); out != "" {
		_ = os.WriteFile(out, pdf, 0o644)
	}

	// Changing anything breaks the signature.
	u, _ := url.Parse(path)
	q := u.Query()
	for _, tamper := range []func(url.Values) string{
		func(v url.Values) string { v.Set("sig", strings.Repeat("0", 64)); return u.Path },
		func(v url.Values) string { v.Set("u", h.login().id); return u.Path },
		func(v url.Values) string { v.Set("exp", fmt.Sprint(time.Now().Add(time.Hour).Unix())); return u.Path },
		func(url.Values) string { return "/v1/statements/2026-01" },
	} {
		v := url.Values{}
		for k := range q {
			v.Set(k, q.Get(k))
		}
		p := tamper(v)
		if status, _, _ := h.raw("GET", p+"?"+v.Encode(), "", nil); status != 403 {
			t.Errorf("tampered link %s = %d", v.Encode(), status)
		}
	}
}
