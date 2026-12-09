package app_test

import (
	"testing"

	"subidha360/backend/internal/payout"
)

func TestReceiptsFollowTheLedger(t *testing.T) {
	h := newHarness(t)
	admin := h.admin()
	seeker := h.login()
	provider := h.provider(ktmLat, ktmLng, 2000, plumbing)
	stranger := h.login()
	h.topUp(seeker, 100000)

	jobID := h.createJob(seeker, ktmLat, ktmLng, plumbing)
	h.must(200, "POST", "/v1/jobs/"+jobID+"/bids/"+h.bid(provider, jobID, 50000)+"/accept", seeker.access, nil)
	h.must(409, "GET", "/v1/jobs/"+jobID+"/receipt", seeker.access, nil)

	h.startWork(seeker, provider, jobID)
	h.must(200, "POST", "/v1/jobs/"+jobID+"/confirm", provider.access, nil)
	h.must(200, "POST", "/v1/jobs/"+jobID+"/confirm", seeker.access, nil)

	h.must(404, "GET", "/v1/jobs/"+jobID+"/receipt", stranger.access, nil)

	mine := h.must(200, "GET", "/v1/jobs/"+jobID+"/receipt", seeker.access, nil)
	if mine["role"] != "customer" || mine["paid_paisa"] != 50000.0 || mine["refunded_paisa"] != 0.0 {
		t.Fatalf("customer copy = %v", mine)
	}
	if _, ok := mine["fee_paisa"]; ok {
		t.Fatalf("the customer copy must not show the provider's fee: %v", mine)
	}
	if mine["number"] != payout.ReceiptNumber(jobID) {
		t.Fatalf("number = %v", mine["number"])
	}

	theirs := h.must(200, "GET", "/v1/jobs/"+jobID+"/receipt", provider.access, nil)
	if theirs["role"] != "provider" || theirs["provider_paisa"] != 45000.0 || theirs["fee_paisa"] != 5000.0 {
		t.Fatalf("provider copy = %v", theirs)
	}
	if _, ok := theirs["vat_paisa"]; ok {
		t.Fatalf("no VAT before the company is registered for it: %v", theirs)
	}

	h.must(200, "PUT", "/v1/admin/settings", admin.access, map[string]any{
		"company_name": "Subidha360 Pvt. Ltd.", "pan": "609876543", "vat_registered": true,
	})
	t.Cleanup(func() { h.must(200, "PUT", "/v1/admin/settings", admin.access, map[string]any{}) })
	theirs = h.must(200, "GET", "/v1/jobs/"+jobID+"/receipt", provider.access, nil)
	// Rs 50 fee with 13% VAT inside it: Rs 44.25 plus Rs 5.75.
	if theirs["vat_paisa"] != 575.0 || theirs["fee_ex_vat_paisa"] != 4425.0 {
		t.Fatalf("VAT split = %v / %v", theirs["fee_ex_vat_paisa"], theirs["vat_paisa"])
	}
	company := theirs["company"].(map[string]any)
	if company["pan"] != "609876543" || company["vat_registered"] != true {
		t.Fatalf("company = %v", company)
	}
}

func TestReceiptForRefundedJob(t *testing.T) {
	h := newHarness(t)
	seeker := h.login()
	provider := h.provider(ktmLat, ktmLng, 2000, plumbing)
	h.topUp(seeker, 50000)
	jobID := h.createJob(seeker, ktmLat, ktmLng, plumbing)
	h.must(200, "POST", "/v1/jobs/"+jobID+"/bids/"+h.bid(provider, jobID, 30000)+"/accept", seeker.access, nil)
	h.must(200, "POST", "/v1/jobs/"+jobID+"/cancel", provider.access, map[string]string{"reason": "Van broke down"})

	r := h.must(200, "GET", "/v1/jobs/"+jobID+"/receipt", seeker.access, nil)
	if r["paid_paisa"] != 30000.0 || r["refunded_paisa"] != 30000.0 {
		t.Fatalf("refund receipt = %v", r)
	}
}

func TestSplitVAT(t *testing.T) {
	for _, c := range []struct{ gross, net, vat int64 }{
		{11300, 10000, 1300}, {5000, 4425, 575}, {0, 0, 0}, {1, 1, 0},
	} {
		if net, vat := payout.SplitVAT(c.gross); net != c.net || vat != c.vat {
			t.Errorf("SplitVAT(%d) = %d, %d; want %d, %d", c.gross, net, vat, c.net, c.vat)
		}
	}
}
