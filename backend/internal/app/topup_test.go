package app_test

import (
	"context"
	"io"
	"net/http"
	"strings"
	"sync"
	"sync/atomic"
	"testing"

	"subidha360/backend/internal/app"
	"subidha360/backend/internal/topup"
	"subidha360/backend/internal/wallet"
)

// fakeGateway answers each top-up with whatever the test has set for it.
type fakeGateway struct {
	mu       sync.Mutex
	outcomes map[string]topup.Outcome
	gaveUp   map[string]bool
	checks   atomic.Int32
	down     bool
}

func (f *fakeGateway) Method() string { return "esewa" }

func (f *fakeGateway) Start(_ context.Context, t topup.TopUp, _ topup.Payer, returnURL string) (topup.Started, error) {
	if f.down {
		return topup.Started{}, io.ErrUnexpectedEOF
	}
	return topup.Started{Form: &topup.Form{Action: "https://gateway.test/pay", Fields: [][2]string{
		{"transaction_uuid", t.ID}, {"success_url", returnURL},
	}}}, nil
}

func (f *fakeGateway) Check(_ context.Context, t topup.TopUp, gaveUp bool) (topup.Outcome, string, error) {
	f.checks.Add(1)
	f.mu.Lock()
	defer f.mu.Unlock()
	if gaveUp {
		f.gaveUp[t.ID] = true
	}
	return f.outcomes[t.ID], "REF-" + t.ID[:4], nil
}

func (f *fakeGateway) set(id string, o topup.Outcome) {
	f.mu.Lock()
	f.outcomes[id] = o
	f.mu.Unlock()
}

func topUpHarness(t *testing.T) (*harness, *fakeGateway) {
	g := &fakeGateway{outcomes: map[string]topup.Outcome{}, gaveUp: map[string]bool{}}
	h := newHarness(t, func(d *app.Deps) {
		d.Gateways = []topup.Gateway{g}
		d.Config.AppURL = "http://web.test"
	})
	return h, g
}

// browse opens a /v1/pay page the way a browser would, without following
// redirects, and returns the status, the redirect target and the page.
func (h *harness) browse(path string) (int, string, string) {
	h.t.Helper()
	client := &http.Client{CheckRedirect: func(*http.Request, []*http.Request) error { return http.ErrUseLastResponse }}
	res, err := client.Get(h.srv.URL + path)
	if err != nil {
		h.t.Fatal(err)
	}
	defer res.Body.Close()
	body, _ := io.ReadAll(res.Body)
	return res.StatusCode, res.Header.Get("Location"), string(body)
}

func (h *harness) beginTopUp(a account, paisa int64, client string) (string, string) {
	h.t.Helper()
	m := h.must(201, "POST", "/v1/wallet/top-ups", a.access, map[string]any{"method": "esewa", "amount_paisa": paisa, "client": client})
	return m["top_up"].(map[string]any)["id"].(string), m["pay_url"].(string)
}

func TestTopUpCreditsOnceWhenTheGatewaySaysPaid(t *testing.T) {
	h, g := topUpHarness(t)
	a := h.login()

	m := h.must(200, "GET", "/v1/wallet/top-ups/methods", a.access, nil)
	if methods := m["methods"].([]any); len(methods) != 1 || methods[0] != "esewa" {
		t.Fatalf("methods = %v", m)
	}

	id, payURL := h.beginTopUp(a, 50000, "web")
	if !strings.HasSuffix(payURL, "/v1/pay/"+id) {
		t.Fatalf("pay_url = %s", payURL)
	}
	// The pay page posts a form to the gateway that leads back here.
	status, _, page := h.browse("/v1/pay/" + id)
	if status != 200 || !strings.Contains(page, `action="https://gateway.test/pay"`) || !strings.Contains(page, "/v1/pay/"+id+"/return") {
		t.Fatalf("pay page %d: %s", status, page)
	}

	// Coming back before the gateway confirms credits nothing.
	status, loc, _ := h.browse("/v1/pay/" + id + "/return")
	if status != 302 || loc != "http://web.test/home?tab=wallet&top_up="+id {
		t.Fatalf("return = %d %s", status, loc)
	}
	h.wantBalance(wallet.UserAccount(a.id), 0)
	if got := h.must(200, "GET", "/v1/wallet/top-ups/"+id, a.access, nil)["status"]; got != "pending" {
		t.Fatalf("status = %v", got)
	}

	// Once paid, coming back any number of times credits exactly once.
	g.set(id, topup.Paid)
	var wg sync.WaitGroup
	for range 5 {
		wg.Add(1)
		go func() {
			defer wg.Done()
			h.browse("/v1/pay/" + id + "/return")
		}()
	}
	wg.Wait()
	h.browse("/v1/pay/" + id + "/return")
	h.wantBalance(wallet.UserAccount(a.id), 50000)
	got := h.must(200, "GET", "/v1/wallet/top-ups/"+id, a.access, nil)
	if got["status"] != "paid" || got["reference"] == "" {
		t.Fatalf("top-up = %v", got)
	}
	// A settled top-up is not asked about again.
	before := g.checks.Load()
	h.browse("/v1/pay/" + id + "/return")
	h.must(200, "GET", "/v1/wallet/top-ups/"+id, a.access, nil)
	if g.checks.Load() != before {
		t.Fatal("asked the gateway about a settled top-up")
	}
	// The pay page of a paid top-up goes to the wallet instead of paying again.
	if status, loc, _ := h.browse("/v1/pay/" + id); status != 302 || !strings.Contains(loc, "top_up="+id) {
		t.Fatalf("pay page after paying = %d %s", status, loc)
	}
	h.assertBooksBalance()
}

func TestFailedTopUpCreditsNothing(t *testing.T) {
	h, g := topUpHarness(t)
	a := h.login()
	id, _ := h.beginTopUp(a, 20000, "app")

	h.browse("/v1/pay/" + id + "/return/gave-up")
	g.mu.Lock()
	sentBack := g.gaveUp[id]
	g.mu.Unlock()
	if !sentBack {
		t.Fatal("the gateway was not told the payer came back unpaid")
	}
	g.set(id, topup.Failed)
	status, loc, page := h.browse("/v1/pay/" + id + "/return/gave-up")
	if status != 200 || loc != "" || !strings.Contains(page, "Payment not completed") {
		t.Fatalf("app payer return = %d %s %s", status, loc, page)
	}
	if got := h.must(200, "GET", "/v1/wallet/top-ups/"+id, a.access, nil)["status"]; got != "failed" {
		t.Fatalf("status = %v", got)
	}
	// A later "paid" for a failed top-up changes nothing.
	g.set(id, topup.Paid)
	h.browse("/v1/pay/" + id + "/return")
	h.wantBalance(wallet.UserAccount(a.id), 0)
}

func TestAppPayersAreToldToGoBack(t *testing.T) {
	h, g := topUpHarness(t)
	a := h.login()
	id, _ := h.beginTopUp(a, 20000, "app")
	g.set(id, topup.Paid)
	status, loc, page := h.browse("/v1/pay/" + id + "/return")
	if status != 200 || loc != "" || !strings.Contains(page, "Rs 200 added") {
		t.Fatalf("return = %d %s %s", status, loc, page)
	}
	h.wantBalance(wallet.UserAccount(a.id), 20000)
}

func TestTopUpRules(t *testing.T) {
	h, g := topUpHarness(t)
	a, b := h.login(), h.login()

	for _, body := range []map[string]any{
		{"method": "esewa", "amount_paisa": 500},
		{"method": "esewa", "amount_paisa": 10_000_100},
		{"method": "esewa", "amount_paisa": 10050},
		{"method": "paypal", "amount_paisa": 10000},
	} {
		h.must(400, "POST", "/v1/wallet/top-ups", a.access, body)
	}
	h.must(401, "POST", "/v1/wallet/top-ups", "", map[string]any{"method": "esewa", "amount_paisa": 10000})

	id, _ := h.beginTopUp(a, 10000, "web")
	// Someone else cannot see it.
	h.must(404, "GET", "/v1/wallet/top-ups/"+id, b.access, nil)
	if status, _, _ := h.browse("/v1/pay/not-a-top-up"); status != 404 {
		t.Fatalf("unknown pay page = %d", status)
	}

	g.down = true
	status, m := h.call("POST", "/v1/wallet/top-ups", a.access, map[string]any{"method": "esewa", "amount_paisa": 10000})
	if status != 502 {
		t.Fatalf("gateway down = %d %v", status, m)
	}
}
