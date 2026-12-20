package topup

import (
	"html/template"
	"net/http"
	"strings"

	"subidha360/backend/internal/auth"
	"subidha360/backend/internal/platform/httpx"
)

// Routes registers the top-up endpoints. The /v1/pay pages are opened in a
// browser, without a sign-in: the top-up's own hard-to-guess ID is what
// they go by, and they never show or change anything but that payment.
func (s *Service) Routes(mux *http.ServeMux, a *auth.Service) {
	mux.Handle("GET /v1/wallet/top-ups/methods", a.Require(s.handleMethods))
	mux.Handle("POST /v1/wallet/top-ups", a.Require(s.handleBegin))
	mux.Handle("GET /v1/wallet/top-ups/{id}", a.Require(s.handleGet))
	mux.HandleFunc("GET /v1/pay/{id}", s.handlePay)
	mux.HandleFunc("GET /v1/pay/{id}/return", s.handleReturn)
	mux.HandleFunc("GET /v1/pay/{id}/return/gave-up", s.handleReturn)
}

// requestBase is this server's address as the caller reached it.
func requestBase(r *http.Request) string {
	scheme := "http"
	if r.TLS != nil || strings.EqualFold(r.Header.Get("X-Forwarded-Proto"), "https") {
		scheme = "https"
	}
	return scheme + "://" + r.Host
}

func (s *Service) handleMethods(w http.ResponseWriter, r *http.Request) {
	httpx.JSON(w, http.StatusOK, map[string]any{
		"methods":   s.Methods(),
		"min_paisa": MinPaisa,
		"max_paisa": MaxPaisa,
	})
}

func (s *Service) handleBegin(w http.ResponseWriter, r *http.Request) {
	var req struct {
		Method      string `json:"method"`
		AmountPaisa int64  `json:"amount_paisa"`
		// Client is "app" for the phone app, whose payers are told to go
		// back to it, or "web" to send them back to the website's wallet.
		Client string `json:"client"`
	}
	if err := httpx.Decode(w, r, &req); err != nil {
		httpx.Error(w, err)
		return
	}
	base := requestBase(r)
	t, err := s.Begin(r.Context(), auth.UserID(r.Context()), req.Method, req.AmountPaisa, req.Client, base)
	if err != nil {
		httpx.Error(w, err)
		return
	}
	httpx.JSON(w, http.StatusCreated, map[string]any{"top_up": t, "pay_url": s.PayPageURL(base, t.ID)})
}

func (s *Service) handleGet(w http.ResponseWriter, r *http.Request) {
	t, err := s.Get(r.Context(), auth.UserID(r.Context()), r.PathValue("id"))
	if err != nil {
		httpx.Error(w, err)
		return
	}
	httpx.JSON(w, http.StatusOK, t)
}

var page = template.Must(template.New("pay").Parse(`<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="robots" content="noindex">
<title>{{.Title}} · Subidha 360</title>
<style>
body{margin:0;min-height:100vh;display:flex;align-items:center;justify-content:center;
font-family:system-ui,-apple-system,"Segoe UI",Roboto,sans-serif;background:#F3F5F8;color:#0F1B2D}
main{max-width:360px;padding:32px 24px;text-align:center}
h1{font-size:22px;margin:0 0 8px}
p{margin:0 0 20px;color:#4A5667;line-height:1.5}
button,a.button{display:inline-block;border:0;border-radius:10px;padding:12px 22px;
background:#1A5A9C;color:#fff;font-size:16px;text-decoration:none;cursor:pointer}
@media (prefers-color-scheme:dark){body{background:#0F172A;color:#E6EBF2}p{color:#A9B4C4}
button,a.button{background:#8FB9EE;color:#0F172A}}
</style>
</head>
<body>
<main>
<h1>{{.Title}}</h1>
<p>{{.Body}}</p>
{{with .Form}}<form id="pay" method="post" action="{{.Action}}">
{{range .Fields}}<input type="hidden" name="{{index . 0}}" value="{{index . 1}}">
{{end}}<button type="submit">Continue</button>
</form>
<script>document.getElementById("pay").submit()</script>{{end}}
{{with .Link}}<a class="button" href="{{.}}">{{$.LinkText}}</a>{{end}}
</main>
</body>
</html>`))

type pageData struct {
	Title    string
	Body     string
	Form     *Form
	Link     string
	LinkText string
}

func showPage(w http.ResponseWriter, status int, d pageData) {
	w.Header().Set("Content-Type", "text/html; charset=utf-8")
	w.Header().Set("Cache-Control", "no-store")
	w.Header().Set("Referrer-Policy", "no-referrer")
	w.WriteHeader(status)
	_ = page.Execute(w, d)
}

// handlePay sends the payer on to the gateway.
func (s *Service) handlePay(w http.ResponseWriter, r *http.Request) {
	t, err := s.load(r.Context(), r.PathValue("id"))
	if err != nil {
		showPage(w, http.StatusNotFound, pageData{Title: "Payment not found", Body: "This payment link is not valid. Start again from your wallet."})
		return
	}
	if t.Status != StatusPending {
		s.showResult(w, r, t)
		return
	}
	g, ok := s.gateways[t.Method]
	if !ok {
		showPage(w, http.StatusServiceUnavailable, pageData{Title: "Payment unavailable", Body: "This payment method is switched off. Start again from your wallet."})
		return
	}
	if t.PayURL != "" {
		http.Redirect(w, r, t.PayURL, http.StatusFound)
		return
	}
	// Gateways that take a posted form are given a fresh one each time, so
	// the page can be opened again if the first try was closed.
	started, err := g.Start(r.Context(), *t, Payer{}, s.returnURL(requestBase(r), t.ID))
	if err != nil || started.Form == nil {
		showPage(w, http.StatusBadGateway, pageData{Title: "Could not reach " + title(t.Method), Body: "Try again in a moment."})
		return
	}
	showPage(w, http.StatusOK, pageData{Title: "Opening " + title(t.Method), Body: "Taking you to " + title(t.Method) + " to pay.", Form: started.Form})
}

// handleReturn is where the gateway sends the payer back. Whatever the
// gateway put in the address is ignored: the server asks the gateway itself.
func (s *Service) handleReturn(w http.ResponseWriter, r *http.Request) {
	gaveUp := strings.HasSuffix(r.URL.Path, "/gave-up")
	t, err := s.Settle(r.Context(), r.PathValue("id"), gaveUp)
	if err != nil {
		showPage(w, http.StatusNotFound, pageData{Title: "Payment not found", Body: "Open your wallet to see your balance."})
		return
	}
	s.showResult(w, r, t)
}

// showResult sends web payers back to their wallet, and tells app payers to
// go back to the app, which checks the payment when it comes to the front.
func (s *Service) showResult(w http.ResponseWriter, r *http.Request, t *TopUp) {
	if t.Client != ClientApp && s.appURL != "" {
		http.Redirect(w, r, s.AppURL(t.ID), http.StatusFound)
		return
	}
	amount := "Rs " + rupees(t.AmountPaisa)
	switch t.Status {
	case StatusPaid:
		showPage(w, http.StatusOK, pageData{Title: amount + " added", Body: "The money is in your wallet. Go back to the Subidha 360 app."})
	case StatusFailed:
		showPage(w, http.StatusOK, pageData{Title: "Payment not completed", Body: "No money was taken for this. Go back to the Subidha 360 app to try again."})
	default:
		showPage(w, http.StatusOK, pageData{Title: "Checking your payment", Body: title(t.Method) + " has not confirmed it yet. Go back to the Subidha 360 app; your wallet updates as soon as it does."})
	}
}

func title(method string) string {
	switch method {
	case "esewa":
		return "eSewa"
	case "khalti":
		return "Khalti"
	}
	return method
}
