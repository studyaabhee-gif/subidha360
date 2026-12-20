package app_test

import (
	"bytes"
	"context"
	"encoding/json"
	"fmt"
	"net/http"
	"strings"
	"testing"
	"time"

	"go.mongodb.org/mongo-driver/v2/bson"

	"subidha360/backend/internal/platform/mongodb"
)

// loginOn logs in a new person from an app install with the given device ID.
func (h *harness) loginOn(device string) account {
	h.t.Helper()
	phone := fmt.Sprintf("+9779%09d", h.phone.Add(1))
	h.must(204, "POST", "/v1/auth/otp/request", "", map[string]string{"phone": phone})
	body, _ := json.Marshal(map[string]string{"phone": phone, "code": h.sms.code(phone)})
	req, _ := http.NewRequest("POST", h.srv.URL+"/v1/auth/otp/verify", bytes.NewReader(body))
	req.Header.Set("X-Device-ID", device)
	res, err := http.DefaultClient.Do(req)
	if err != nil {
		h.t.Fatal(err)
	}
	defer res.Body.Close()
	var m map[string]any
	if err := json.NewDecoder(res.Body).Decode(&m); err != nil || res.StatusCode != 200 {
		h.t.Fatalf("login on %s = %d %v", device, res.StatusCode, m)
	}
	tokens := m["tokens"].(map[string]any)
	return account{
		id: m["user"].(map[string]any)["id"].(string), phone: phone,
		access: tokens["access_token"].(string), refresh: tokens["refresh_token"].(string),
	}
}

func (h *harness) fraudSweep() {
	h.t.Helper()
	if err := h.app.Fraud.Sweep(context.Background(), time.Now().UTC()); err != nil {
		h.t.Fatal(err)
	}
}

// flagsFor returns the details of each automatic flag with reason about id.
func (h *harness) flagsFor(id, reason string) []string {
	h.t.Helper()
	cur, err := h.db.Collection(mongodb.Flags).Find(context.Background(), bson.M{"reported_id": id, "reason": reason})
	if err != nil {
		h.t.Fatal(err)
	}
	var rows []struct {
		Details string `bson:"details"`
	}
	if err := cur.All(context.Background(), &rows); err != nil {
		h.t.Fatal(err)
	}
	out := make([]string, len(rows))
	for i, r := range rows {
		out[i] = r.Details
	}
	return out
}

func TestFraudRepeatedCancellations(t *testing.T) {
	h := newHarness(t)
	p := h.provider(ktmLat, ktmLng, 2000, plumbing)
	seeker := h.login()
	h.topUp(seeker, 50000)
	for i := range 3 {
		jobID := h.createJob(seeker, ktmLat, ktmLng, plumbing)
		h.must(200, "POST", "/v1/jobs/"+jobID+"/bids/"+h.bid(p, jobID, 50000)+"/accept", seeker.access, nil)
		h.must(200, "POST", "/v1/jobs/"+jobID+"/cancel", seeker.access, map[string]string{"reason": fmt.Sprint("Changed my mind ", i)})
	}
	// Cancelling before hiring anyone costs nobody anything.
	browser := h.login()
	for range 4 {
		jobID := h.createJob(browser, ktmLat, ktmLng, plumbing)
		h.must(200, "POST", "/v1/jobs/"+jobID+"/cancel", browser.access, map[string]string{"reason": "Not needed"})
	}

	h.fraudSweep()
	h.fraudSweep()
	got := h.flagsFor(seeker.id, "repeat_cancellations")
	if len(got) != 1 || !strings.Contains(got[0], "Cancelled 3 jobs") {
		t.Fatalf("seeker flags = %v", got)
	}
	if got := h.flagsFor(p.id, "repeat_cancellations"); len(got) != 0 {
		t.Fatalf("the provider who was cancelled on was flagged: %v", got)
	}
	if got := h.flagsFor(browser.id, "repeat_cancellations"); len(got) != 0 {
		t.Fatalf("cancelling open jobs was flagged: %v", got)
	}
	// It shows in the admin queue as an automatic flag.
	admin := h.admin()
	flags := items(h.must(200, "GET", "/v1/admin/flags?person="+seeker.id, admin.access, nil))
	if len(flags) != 1 || flags[0]["reason"] != "repeat_cancellations" {
		t.Fatalf("admin flags = %v", flags)
	}
}

func TestFraudManyDisputes(t *testing.T) {
	h := newHarness(t)
	p := h.provider(ktmLat, ktmLng, 2000, plumbing)
	seeker := h.login()
	h.topUp(seeker, 150000)
	for range 3 {
		jobID := h.createJob(seeker, ktmLat, ktmLng, plumbing)
		h.must(200, "POST", "/v1/jobs/"+jobID+"/bids/"+h.bid(p, jobID, 50000)+"/accept", seeker.access, nil)
		h.startWork(seeker, p, jobID)
		h.must(200, "POST", "/v1/jobs/"+jobID+"/dispute", seeker.access, map[string]string{"reason": "Not finished"})
	}
	h.fraudSweep()
	if got := h.flagsFor(seeker.id, "many_disputes"); len(got) != 1 || !strings.Contains(got[0], "raised 3") {
		t.Fatalf("seeker flags = %v", got)
	}
	if got := h.flagsFor(p.id, "many_disputes"); len(got) != 1 || !strings.Contains(got[0], "raised 0") {
		t.Fatalf("provider flags = %v", got)
	}
}

func TestFraudSharedPhone(t *testing.T) {
	h := newHarness(t)
	admin := h.admin()

	// Two people on one phone, such as a couple, is not a sign.
	h.loginOn("family-phone-0001")
	h.loginOn("family-phone-0001")

	// Three is.
	farm := []account{h.loginOn("farm-phone-000001"), h.loginOn("farm-phone-000001"), h.loginOn("farm-phone-000001")}

	// So is coming back on the phone of a suspended account.
	banned := h.loginOn("banned-phone-0001")
	h.must(200, "POST", "/v1/admin/users/"+banned.id+"/suspend", admin.access, map[string]string{"reason": "Fake reviews"})
	returner := h.login()
	// A refresh also counts as signing in on the phone.
	body, _ := json.Marshal(map[string]string{"refresh_token": returner.refresh})
	req, _ := http.NewRequest("POST", h.srv.URL+"/v1/auth/refresh", bytes.NewReader(body))
	req.Header.Set("X-Device-ID", "banned-phone-0001")
	res, err := http.DefaultClient.Do(req)
	if err != nil || res.StatusCode != 200 {
		t.Fatalf("refresh = %v %v", res, err)
	}
	res.Body.Close()

	// IDs that are not ours are ignored.
	h.loginOn("x")
	h.loginOn("x")
	h.loginOn("x")

	h.fraudSweep()
	h.fraudSweep()
	for _, a := range farm {
		got := h.flagsFor(a.id, "shared_device")
		if len(got) != 1 || !strings.Contains(got[0], "2 other accounts") {
			t.Fatalf("farm account flags = %v", got)
		}
	}
	got := h.flagsFor(returner.id, "shared_device")
	if len(got) != 1 || !strings.Contains(got[0], "(suspended)") || !strings.Contains(got[0], banned.phone) {
		t.Fatalf("returning account flags = %v", got)
	}
	if got := h.flagsFor(banned.id, "shared_device"); len(got) != 0 {
		t.Fatalf("the suspended account itself was flagged: %v", got)
	}
	n, err := h.db.Collection(mongodb.Flags).CountDocuments(context.Background(), bson.M{"reason": "shared_device"})
	if err != nil || n != 4 {
		t.Fatalf("%d shared-phone flags, want 4 (%v)", n, err)
	}

	// The admin sees the accounts sharing the phone.
	d := h.must(200, "GET", "/v1/admin/users/"+farm[0].id, admin.access, nil)
	linked := d["linked_accounts"].([]any)
	if len(linked) != 2 {
		t.Fatalf("linked accounts = %v", linked)
	}
	ids := map[string]bool{}
	for _, l := range linked {
		ids[l.(map[string]any)["id"].(string)] = true
	}
	if !ids[farm[1].id] || !ids[farm[2].id] {
		t.Fatalf("linked accounts = %v", linked)
	}
	d = h.must(200, "GET", "/v1/admin/users/"+returner.id, admin.access, nil)
	if l := d["linked_accounts"].([]any); len(l) != 1 || l[0].(map[string]any)["suspended"] != true {
		t.Fatalf("returner linked = %v", l)
	}

	// Deleting an account forgets its phones.
	h.must(204, "DELETE", "/v1/me", farm[2].access, map[string]string{"confirm": "DELETE"})
	d = h.must(200, "GET", "/v1/admin/users/"+farm[0].id, admin.access, nil)
	if l := d["linked_accounts"].([]any); len(l) != 1 {
		t.Fatalf("after deletion linked = %v", l)
	}
}
