package app_test

import (
	"strings"
	"testing"
)

func TestEmergencyContactIsChecked(t *testing.T) {
	h := newHarness(t)
	a := h.login()
	h.must(400, "PUT", "/v1/me/emergency-contact", a.access, map[string]string{"name": "", "phone": "9812345678"})
	h.must(400, "PUT", "/v1/me/emergency-contact", a.access, map[string]string{"name": "Didi", "phone": "12345"})
	saved := h.must(200, "PUT", "/v1/me/emergency-contact", a.access, map[string]string{"name": "Didi", "phone": "98 1234 5678"})
	if saved["phone"] != "+9779812345678" {
		t.Fatalf("saved = %v", saved)
	}
	me := h.must(200, "GET", "/v1/me", a.access, nil)
	if c, _ := me["emergency_contact"].(map[string]any); c["name"] != "Didi" {
		t.Fatalf("me = %v", me)
	}
	h.must(204, "DELETE", "/v1/me/emergency-contact", a.access, nil)
	if me := h.must(200, "GET", "/v1/me", a.access, nil); me["emergency_contact"] != nil {
		t.Fatalf("after removing = %v", me["emergency_contact"])
	}
}

func TestSOSAlertsTheTeamAndTheContact(t *testing.T) {
	h := newHarness(t)
	seeker := h.login()
	provider := h.provider(ktmLat, ktmLng, 2000, plumbing)
	stranger := h.login()
	h.must(200, "PUT", "/v1/me/emergency-contact", seeker.access, map[string]string{"name": "Didi", "phone": "9812345678"})
	h.topUp(seeker, 50000)
	jobID := h.createJob(seeker, ktmLat, ktmLng, plumbing)

	// Only for booked or running jobs, and only for the two people in it.
	h.must(409, "POST", "/v1/jobs/"+jobID+"/sos", seeker.access, nil)
	h.must(200, "POST", "/v1/jobs/"+jobID+"/bids/"+h.bid(provider, jobID, 50000)+"/accept", seeker.access, nil)
	h.must(404, "POST", "/v1/jobs/"+jobID+"/sos", stranger.access, nil)

	admin := h.admin()
	adminLive := h.connect(admin)
	adminLive.sync()

	res := h.must(200, "POST", "/v1/jobs/"+jobID+"/sos", seeker.access, map[string]float64{"lat": 27.7, "lng": 85.3})
	if res["team_alerted"] != true || res["contact_alerted"] != true || res["contact_name"] != "Didi" {
		t.Fatalf("sos = %v", res)
	}
	if ev := adminLive.await("safety.sos"); ev == nil || ev["data"].(map[string]any)["job_id"] != jobID {
		t.Fatalf("admins not alerted live: %v", ev)
	}
	texts := h.sms.alerts["+9779812345678"]
	if len(texts) != 1 || !strings.Contains(texts[0], "SOS") || !strings.Contains(texts[0], "maps.google.com/?q=27.70000,85.30000") {
		t.Fatalf("contact texts = %v", texts)
	}

	// A second press straight away is the same alert: no second text.
	again := h.must(200, "POST", "/v1/jobs/"+jobID+"/sos", seeker.access, nil)
	if again["already_received"] != true || len(h.sms.alerts["+9779812345678"]) != 1 {
		t.Fatalf("second press = %v, texts %v", again, h.sms.alerts)
	}

	// The provider can ask for help too; without a contact, the team still hears.
	if res := h.must(200, "POST", "/v1/jobs/"+jobID+"/sos", provider.access, nil); res["team_alerted"] != true || res["contact_alerted"] != false {
		t.Fatalf("provider sos = %v", res)
	}

	flags := h.must(200, "GET", "/v1/admin/flags", admin.access, nil)["items"].([]any)
	sos := 0
	for _, f := range flags {
		if f.(map[string]any)["reason"] == "sos" {
			sos++
		}
	}
	if sos != 2 {
		t.Fatalf("sos flags = %d in %v", sos, flags)
	}
}
