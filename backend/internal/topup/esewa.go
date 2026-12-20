package topup

import (
	"context"
	"crypto/hmac"
	"crypto/sha256"
	"encoding/base64"
	"encoding/json"
	"fmt"
	"io"
	"net/http"
	"net/url"
	"strconv"
	"time"
)

// eSewa's published test merchant. Anyone may use it; it moves no real money.
const (
	EsewaTestProductCode = "EPAYTEST"
	EsewaTestSecretKey   = "8gBm/:&EnhH.1/q"
)

// EsewaEndpoints are where eSewa's payment page and status check live.
type EsewaEndpoints struct {
	Form   string
	Status string
}

var (
	EsewaTest = EsewaEndpoints{
		Form:   "https://rc-epay.esewa.com.np/api/epay/main/v2/form",
		Status: "https://rc.esewa.com.np/api/epay/transaction/status/",
	}
	EsewaLive = EsewaEndpoints{
		Form:   "https://epay.esewa.com.np/api/epay/main/v2/form",
		Status: "https://esewa.com.np/api/epay/transaction/status/",
	}
)

// Esewa takes payments through eSewa ePay version 2: the browser posts a
// signed form to eSewa, and the result is confirmed with eSewa's status check.
type Esewa struct {
	ProductCode string
	SecretKey   string
	Endpoints   EsewaEndpoints
	HTTP        *http.Client
}

func NewEsewa(productCode, secretKey string, endpoints EsewaEndpoints) *Esewa {
	return &Esewa{
		ProductCode: productCode,
		SecretKey:   secretKey,
		Endpoints:   endpoints,
		HTTP:        &http.Client{Timeout: 15 * time.Second},
	}
}

func (e *Esewa) Method() string { return "esewa" }

// rupees writes an amount the way eSewa expects it: whole rupees.
func rupees(paisa int64) string { return strconv.FormatInt(paisa/100, 10) }

// Sign makes eSewa's signature: HMAC-SHA256 over "name=value" pairs, joined
// by commas, in the order the field names are listed.
func (e *Esewa) Sign(fields map[string]string, names []string) string {
	message := ""
	for i, name := range names {
		if i > 0 {
			message += ","
		}
		message += name + "=" + fields[name]
	}
	mac := hmac.New(sha256.New, []byte(e.SecretKey))
	mac.Write([]byte(message))
	return base64.StdEncoding.EncodeToString(mac.Sum(nil))
}

func (e *Esewa) Start(_ context.Context, t TopUp, _ Payer, returnURL string) (Started, error) {
	amount := rupees(t.AmountPaisa)
	signed := map[string]string{
		"total_amount":     amount,
		"transaction_uuid": t.ID,
		"product_code":     e.ProductCode,
	}
	names := []string{"total_amount", "transaction_uuid", "product_code"}
	return Started{Form: &Form{
		Action: e.Endpoints.Form,
		Fields: [][2]string{
			{"amount", amount},
			{"tax_amount", "0"},
			{"product_service_charge", "0"},
			{"product_delivery_charge", "0"},
			{"total_amount", amount},
			{"transaction_uuid", t.ID},
			{"product_code", e.ProductCode},
			// eSewa sends the payer to success_url only when paid, and to
			// failure_url otherwise. Both come back here to be checked.
			{"success_url", returnURL},
			{"failure_url", returnURL + "/gave-up"},
			{"signed_field_names", "total_amount,transaction_uuid,product_code"},
			{"signature", e.Sign(signed, names)},
		},
	}}, nil
}

func (e *Esewa) Check(ctx context.Context, t TopUp, gaveUp bool) (Outcome, string, error) {
	q := url.Values{
		"product_code":     {e.ProductCode},
		"total_amount":     {rupees(t.AmountPaisa)},
		"transaction_uuid": {t.ID},
	}
	req, err := http.NewRequestWithContext(ctx, http.MethodGet, e.Endpoints.Status+"?"+q.Encode(), nil)
	if err != nil {
		return Waiting, "", err
	}
	res, err := e.HTTP.Do(req)
	if err != nil {
		return Waiting, "", fmt.Errorf("esewa status: %w", err)
	}
	defer res.Body.Close()
	body, _ := io.ReadAll(io.LimitReader(res.Body, 64<<10))
	var out struct {
		ProductCode     string  `json:"product_code"`
		TransactionUUID string  `json:"transaction_uuid"`
		TotalAmount     float64 `json:"total_amount"`
		Status          string  `json:"status"`
		RefID           *string `json:"ref_id"`
		ErrorMessage    string  `json:"error_message"`
	}
	if err := json.Unmarshal(body, &out); err != nil || out.Status == "" {
		return Waiting, "", fmt.Errorf("esewa status %d: %s", res.StatusCode, body)
	}
	if out.TransactionUUID != t.ID || out.ProductCode != e.ProductCode {
		return Waiting, "", fmt.Errorf("esewa status is for another payment: %s", body)
	}
	switch out.Status {
	case "COMPLETE":
		// Never credit more or less than was asked for.
		if int64(out.TotalAmount*100+0.5) != t.AmountPaisa {
			return Waiting, "", fmt.Errorf("esewa paid %v, expected %s", out.TotalAmount, rupees(t.AmountPaisa))
		}
		ref := ""
		if out.RefID != nil {
			ref = *out.RefID
		}
		return Paid, ref, nil
	case "CANCELED", "FULL_REFUND", "PARTIAL_REFUND":
		// A refund before we credited means the money went back to them.
		return Failed, "", nil
	case "NOT_FOUND":
		// eSewa says this both before the payer has finished and after they
		// left. Only call it failed once eSewa has sent them back unpaid, or
		// long after any session could still be open.
		if gaveUp || time.Since(t.CreatedAt) > abandonedAfter {
			return Failed, "", nil
		}
		return Waiting, "", nil
	default:
		// PENDING and AMBIGUOUS: ask again later.
		return Waiting, "", nil
	}
}
