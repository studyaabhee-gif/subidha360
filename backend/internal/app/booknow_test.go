package app_test

import (
	"context"
	"sync"
	"testing"
	"time"

	"subidha360/backend/internal/wallet"
)

// tapLeakPrice is the built-in fixed price of the tap-leak service.
const tapLeakPrice = 80000

// catPlumbing is the catalogue's plumbing category, which holds tap-leak. The
// other tests use made-up category numbers.
const catPlumbing = 1

func errCode(m map[string]any) any {
	if e, ok := m["error"].(map[string]any); ok {
		return e["code"]
	}
	return nil
}

func (h *harness) bookNow(a account, serviceID string) (int, map[string]any) {
	h.t.Helper()
	return h.call("POST", "/v1/jobs", a.access, map[string]any{
		"category_id": catPlumbing, "service_id": serviceID, "book_now": true,
		"description": "Kitchen tap drips", "address": "Baneshwor", "lat": ktmLat, "lng": ktmLng,
	})
}

func TestBookNowPaysUpFrontAndFirstProviderGetsIt(t *testing.T) {
	h := newHarness(t)
	seeker := h.login()
	first := h.provider(ktmLat, ktmLng, 2000, catPlumbing)
	second := h.provider(ktmLat, ktmLng, 2000, catPlumbing)

	// Without the money, nothing is booked.
	if status, m := h.bookNow(seeker, "tap-leak"); status != 409 || errCode(m) != "insufficient_funds" {
		t.Fatalf("booking without funds = %d %v", status, m)
	}
	if rows := h.must(200, "GET", "/v1/jobs", seeker.access, nil)["items"].([]any); len(rows) != 0 {
		t.Fatalf("a failed booking left %d jobs", len(rows))
	}

	h.topUp(seeker, 100000)
	status, m := h.bookNow(seeker, "tap-leak")
	if status != 201 {
		t.Fatalf("book now = %d %v", status, m)
	}
	jobID := m["id"].(string)
	if m["fixed_price_paisa"] != float64(tapLeakPrice) {
		t.Fatalf("fixed price = %v", m["fixed_price_paisa"])
	}
	h.wantBalance(wallet.UserAccount(seeker.id), 100000-tapLeakPrice)
	h.wantBalance(wallet.EscrowAccount(jobID), tapLeakPrice)

	if !feedIDs(h.must(200, "GET", "/v1/jobs/feed", first.access, nil))[jobID] {
		t.Fatal("a Book now job must reach nearby providers")
	}
	// Book now jobs take no bids.
	if status, m := h.call("POST", "/v1/jobs/"+jobID+"/bids", first.access, map[string]int64{"amount_paisa": 50000}); status != 409 || errCode(m) != "fixed_price_job" {
		t.Fatalf("bid on fixed job = %d %v", status, m)
	}

	taken := h.must(200, "POST", "/v1/jobs/"+jobID+"/take", first.access, nil)
	if taken["status"] != "ACCEPTED" || taken["provider_id"] != first.id {
		t.Fatalf("taken job = %v", taken)
	}
	if status, m := h.call("POST", "/v1/jobs/"+jobID+"/take", second.access, nil); status != 409 || errCode(m) != "job_taken" {
		t.Fatalf("second take = %d %v", status, m)
	}

	// From here it is an ordinary job, paid at the fixed price.
	h.must(200, "POST", "/v1/jobs/"+jobID+"/start", first.access, nil)
	h.must(200, "POST", "/v1/jobs/"+jobID+"/confirm", first.access, nil)
	h.must(200, "POST", "/v1/jobs/"+jobID+"/confirm", seeker.access, nil)
	h.wantBalance(wallet.EscrowAccount(jobID), 0)
	h.wantBalance(wallet.UserAccount(first.id), tapLeakPrice-wallet.Commission(tapLeakPrice, 1000))
	h.assertBooksBalance()
}

func TestBookNowRules(t *testing.T) {
	h := newHarness(t)
	seeker := h.login()
	h.topUp(seeker, 500000)
	// This provider is sent the job, then loses the badge before taking it.
	unverified := h.provider(ktmLat, ktmLng, 2000, catPlumbing)
	stranger := h.provider(farLat, farLng, 2000, catPlumbing)

	// Only services with a fixed price can be booked at once.
	if status, m := h.bookNow(seeker, "water-pump"); status != 400 || errCode(m) != "no_fixed_price" {
		t.Fatalf("service without a fixed price = %d %v", status, m)
	}

	_, m := h.bookNow(seeker, "tap-leak")
	jobID := m["id"].(string)
	h.must(204, "PUT", "/v1/admin/providers/"+unverified.id+"/verified", h.admin().access, map[string]any{"verified": false})
	if status, m := h.call("POST", "/v1/jobs/"+jobID+"/take", unverified.access, nil); status != 403 || errCode(m) != "verification_required" {
		t.Fatalf("unverified take = %d %v", status, m)
	}
	// A provider the job was never sent to cannot see or take it.
	h.must(404, "POST", "/v1/jobs/"+jobID+"/take", stranger.access, nil)

	// Ordinary jobs still need bids.
	nearby := h.provider(ktmLat, ktmLng, 2000, catPlumbing)
	bidJob := h.createJob(seeker, ktmLat, ktmLng, catPlumbing)
	if status, m := h.call("POST", "/v1/jobs/"+bidJob+"/take", nearby.access, nil); status != 400 || errCode(m) != "bid_required" {
		t.Fatalf("take on a bid job = %d %v", status, m)
	}
}

func TestCancellingBookNowBeforeItIsTakenRefunds(t *testing.T) {
	h := newHarness(t)
	seeker := h.login()
	h.provider(ktmLat, ktmLng, 2000, catPlumbing)
	h.topUp(seeker, tapLeakPrice)
	_, m := h.bookNow(seeker, "tap-leak")
	jobID := m["id"].(string)

	h.must(200, "POST", "/v1/jobs/"+jobID+"/cancel", seeker.access, map[string]string{"reason": "Fixed it myself"})
	h.wantBalance(wallet.UserAccount(seeker.id), tapLeakPrice)
	h.wantBalance(wallet.EscrowAccount(jobID), 0)
	h.assertBooksBalance()
}

func TestUntakenBookNowExpiresAndRefunds(t *testing.T) {
	h := newHarness(t)
	seeker := h.login()
	h.topUp(seeker, tapLeakPrice)
	_, m := h.bookNow(seeker, "tap-leak")
	jobID := m["id"].(string)

	ctx := context.Background()
	for _, offset := range []time.Duration{6 * time.Minute, 12 * time.Minute} {
		if err := h.app.Jobs.AdvanceExpired(ctx, time.Now().Add(offset)); err != nil {
			t.Fatal(err)
		}
	}
	if got := h.jobStatus(seeker, jobID); got != "EXPIRED" {
		t.Fatalf("status = %s", got)
	}
	h.wantBalance(wallet.UserAccount(seeker.id), tapLeakPrice)
	h.wantBalance(wallet.EscrowAccount(jobID), 0)
	h.assertBooksBalance()
}

func TestConcurrentTakesPickOneProvider(t *testing.T) {
	h := newHarness(t)
	seeker := h.login()
	providers := []account{
		h.provider(ktmLat, ktmLng, 2000, catPlumbing),
		h.provider(ktmLat, ktmLng, 2000, catPlumbing),
		h.provider(ktmLat, ktmLng, 2000, catPlumbing),
	}
	h.topUp(seeker, tapLeakPrice)
	_, m := h.bookNow(seeker, "tap-leak")
	jobID := m["id"].(string)

	var wg sync.WaitGroup
	var mu sync.Mutex
	wins := 0
	for _, p := range providers {
		wg.Add(1)
		go func() {
			defer wg.Done()
			if status, _ := h.call("POST", "/v1/jobs/"+jobID+"/take", p.access, nil); status == 200 {
				mu.Lock()
				wins++
				mu.Unlock()
			}
		}()
	}
	wg.Wait()
	if wins != 1 {
		t.Fatalf("%d providers took the job, want 1", wins)
	}
	h.wantBalance(wallet.EscrowAccount(jobID), tapLeakPrice)
}
