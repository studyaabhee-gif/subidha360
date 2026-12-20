package topup

import (
	"bytes"
	"context"
	"encoding/json"
	"fmt"
	"io"
	"net/http"
	"strconv"
	"strings"
	"time"
)

// Khalti's addresses. The test one needs a key from test-admin.khalti.com.
const (
	KhaltiTest = "https://dev.khalti.com/api/v2"
	KhaltiLive = "https://khalti.com/api/v2"
)

// Khalti takes payments through Khalti's web checkout (KPG-2): the server
// opens a payment and gets a link, and the result is confirmed with
// Khalti's lookup.
type Khalti struct {
	SecretKey string
	BaseURL   string
	// WebsiteURL is our site, which Khalti shows on its page.
	WebsiteURL string
	HTTP       *http.Client
}

func NewKhalti(secretKey, baseURL, websiteURL string) *Khalti {
	return &Khalti{
		SecretKey:  secretKey,
		BaseURL:    strings.TrimRight(baseURL, "/"),
		WebsiteURL: websiteURL,
		HTTP:       &http.Client{Timeout: 15 * time.Second},
	}
}

func (k *Khalti) Method() string { return "khalti" }

func (k *Khalti) post(ctx context.Context, path string, body any) (int, []byte, error) {
	data, err := json.Marshal(body)
	if err != nil {
		return 0, nil, err
	}
	req, err := http.NewRequestWithContext(ctx, http.MethodPost, k.BaseURL+path, bytes.NewReader(data))
	if err != nil {
		return 0, nil, err
	}
	req.Header.Set("Authorization", "Key "+k.SecretKey)
	req.Header.Set("Content-Type", "application/json")
	res, err := k.HTTP.Do(req)
	if err != nil {
		return 0, nil, err
	}
	defer res.Body.Close()
	out, err := io.ReadAll(io.LimitReader(res.Body, 64<<10))
	return res.StatusCode, out, err
}

// localPhone turns +9779812345678 into the 10 digits Khalti expects.
func localPhone(phone string) string {
	phone = strings.TrimPrefix(phone, "+")
	return strings.TrimPrefix(phone, "977")
}

func (k *Khalti) Start(ctx context.Context, t TopUp, payer Payer, returnURL string) (Started, error) {
	name := payer.Name
	if name == "" {
		name = "Subidha 360 customer"
	}
	status, body, err := k.post(ctx, "/epayment/initiate/", map[string]any{
		"return_url":          returnURL,
		"website_url":         k.WebsiteURL,
		"amount":              t.AmountPaisa,
		"purchase_order_id":   t.ID,
		"purchase_order_name": "Subidha 360 wallet top-up",
		"customer_info": map[string]string{
			"name":  name,
			"phone": localPhone(payer.Phone),
		},
	})
	if err != nil {
		return Started{}, fmt.Errorf("khalti initiate: %w", err)
	}
	var out struct {
		Pidx       string `json:"pidx"`
		PaymentURL string `json:"payment_url"`
	}
	if status != http.StatusOK || json.Unmarshal(body, &out) != nil || out.Pidx == "" || out.PaymentURL == "" {
		return Started{}, fmt.Errorf("khalti initiate %d: %s", status, body)
	}
	return Started{GatewayID: out.Pidx, URL: out.PaymentURL}, nil
}

func (k *Khalti) Check(ctx context.Context, t TopUp, _ bool) (Outcome, string, error) {
	if t.GatewayID == "" {
		return Failed, "", nil
	}
	// Khalti answers expired and cancelled payments with status 400 and the
	// same body, so the body is read whatever the status.
	status, body, err := k.post(ctx, "/epayment/lookup/", map[string]string{"pidx": t.GatewayID})
	if err != nil {
		return Waiting, "", fmt.Errorf("khalti lookup: %w", err)
	}
	var out struct {
		Pidx          string          `json:"pidx"`
		TotalAmount   json.RawMessage `json:"total_amount"`
		Status        string          `json:"status"`
		TransactionID *string         `json:"transaction_id"`
	}
	if json.Unmarshal(body, &out) != nil || out.Status == "" {
		return Waiting, "", fmt.Errorf("khalti lookup %d: %s", status, body)
	}
	if out.Pidx != "" && out.Pidx != t.GatewayID {
		return Waiting, "", fmt.Errorf("khalti lookup is for another payment: %s", body)
	}
	switch out.Status {
	case "Completed":
		paid, err := strconv.ParseInt(strings.Trim(string(out.TotalAmount), `"`), 10, 64)
		if err != nil || paid != t.AmountPaisa {
			return Waiting, "", fmt.Errorf("khalti paid %s, expected %d paisa", out.TotalAmount, t.AmountPaisa)
		}
		ref := ""
		if out.TransactionID != nil {
			ref = *out.TransactionID
		}
		return Paid, ref, nil
	case "Expired", "User canceled", "Refunded", "Partially Refunded":
		return Failed, "", nil
	default:
		// Initiated and Pending: ask again later.
		return Waiting, "", nil
	}
}
