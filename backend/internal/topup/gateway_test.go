package topup

import (
	"context"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
	"time"
)

// The expected value was made with openssl, as eSewa describes: HMAC-SHA256
// of the comma-joined fields, base64. The sample signatures in eSewa's own
// documentation do not come out of their published test key.
func TestEsewaSignature(t *testing.T) {
	e := NewEsewa(EsewaTestProductCode, EsewaTestSecretKey, EsewaTest)
	got := e.Sign(map[string]string{
		"total_amount":     "100",
		"transaction_uuid": "11-201-13",
		"product_code":     "EPAYTEST",
	}, []string{"total_amount", "transaction_uuid", "product_code"})
	if want := "5DZywcrTKD0gia/rsSMcrRHmJl+4Tbol6S+lWgdJ94E="; got != want {
		t.Fatalf("signature = %s, want %s", got, want)
	}
}

func TestEsewaFormIsSignedAndComesBack(t *testing.T) {
	e := NewEsewa(EsewaTestProductCode, EsewaTestSecretKey, EsewaTest)
	s, err := e.Start(context.Background(), TopUp{ID: "abc-1", AmountPaisa: 50000}, Payer{}, "http://api/v1/pay/abc-1/return")
	if err != nil || s.Form == nil {
		t.Fatal(s, err)
	}
	fields := map[string]string{}
	for _, f := range s.Form.Fields {
		fields[f[0]] = f[1]
	}
	if fields["total_amount"] != "500" || fields["amount"] != "500" {
		t.Fatalf("amount fields = %v", fields)
	}
	if fields["success_url"] != "http://api/v1/pay/abc-1/return" || fields["failure_url"] != "http://api/v1/pay/abc-1/return/gave-up" {
		t.Fatalf("return links = %v", fields)
	}
	want := e.Sign(fields, strings.Split(fields["signed_field_names"], ","))
	if fields["signature"] != want {
		t.Fatal("signature does not cover the signed fields")
	}
}

func esewaServer(t *testing.T, reply map[string]any) *Esewa {
	t.Helper()
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		q := r.URL.Query()
		if q.Get("product_code") != "EPAYTEST" || q.Get("total_amount") != "500" || q.Get("transaction_uuid") != "abc-1" {
			t.Errorf("status query = %v", q)
		}
		json.NewEncoder(w).Encode(reply)
	}))
	t.Cleanup(srv.Close)
	return NewEsewa(EsewaTestProductCode, EsewaTestSecretKey, EsewaEndpoints{Status: srv.URL + "/"})
}

func TestEsewaCheck(t *testing.T) {
	recent := TopUp{ID: "abc-1", AmountPaisa: 50000, CreatedAt: time.Now()}
	old := recent
	old.CreatedAt = time.Now().Add(-2 * time.Hour)
	reply := func(status string, amount float64) map[string]any {
		return map[string]any{"product_code": "EPAYTEST", "transaction_uuid": "abc-1", "total_amount": amount, "status": status, "ref_id": "REF9"}
	}
	cases := []struct {
		name    string
		reply   map[string]any
		t       TopUp
		gaveUp  bool
		want    Outcome
		wantErr bool
	}{
		{"complete", reply("COMPLETE", 500), recent, false, Paid, false},
		{"complete for less is refused", reply("COMPLETE", 50), recent, false, Waiting, true},
		{"pending", reply("PENDING", 500), recent, false, Waiting, false},
		{"canceled", reply("CANCELED", 500), recent, false, Failed, false},
		{"not found while paying", reply("NOT_FOUND", 500), recent, false, Waiting, false},
		{"not found after giving up", reply("NOT_FOUND", 500), recent, true, Failed, false},
		{"not found long after", reply("NOT_FOUND", 500), old, false, Failed, false},
		{"another payment", map[string]any{"product_code": "EPAYTEST", "transaction_uuid": "zzz", "total_amount": 500, "status": "COMPLETE"}, recent, false, Waiting, true},
	}
	for _, c := range cases {
		t.Run(c.name, func(t *testing.T) {
			got, ref, err := esewaServer(t, c.reply).Check(context.Background(), c.t, c.gaveUp)
			if got != c.want || (err != nil) != c.wantErr {
				t.Fatalf("Check = %v, %v; want %v, error %v", got, err, c.want, c.wantErr)
			}
			if got == Paid && ref != "REF9" {
				t.Fatalf("reference = %q", ref)
			}
		})
	}
}

func khaltiServer(t *testing.T, lookupStatus int, lookup map[string]any) *Khalti {
	t.Helper()
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.Header.Get("Authorization") != "Key test-key" {
			w.WriteHeader(401)
			return
		}
		var body map[string]any
		json.NewDecoder(r.Body).Decode(&body)
		switch r.URL.Path {
		case "/epayment/initiate/":
			if body["amount"] != float64(50000) || body["purchase_order_id"] != "abc-1" || body["return_url"] != "http://api/return" {
				t.Errorf("initiate body = %v", body)
			}
			if info := body["customer_info"].(map[string]any); info["phone"] != "9812345678" {
				t.Errorf("customer phone = %v", info["phone"])
			}
			json.NewEncoder(w).Encode(map[string]any{"pidx": "PIDX1", "payment_url": "https://pay.khalti.com/?pidx=PIDX1"})
		case "/epayment/lookup/":
			if body["pidx"] != "PIDX1" {
				t.Errorf("lookup body = %v", body)
			}
			w.WriteHeader(lookupStatus)
			json.NewEncoder(w).Encode(lookup)
		default:
			w.WriteHeader(404)
		}
	}))
	t.Cleanup(srv.Close)
	return NewKhalti("test-key", srv.URL, "http://site")
}

func TestKhaltiStart(t *testing.T) {
	k := khaltiServer(t, 200, nil)
	s, err := k.Start(context.Background(), TopUp{ID: "abc-1", AmountPaisa: 50000}, Payer{Name: "Sita", Phone: "+9779812345678"}, "http://api/return")
	if err != nil {
		t.Fatal(err)
	}
	if s.GatewayID != "PIDX1" || s.URL != "https://pay.khalti.com/?pidx=PIDX1" {
		t.Fatalf("started = %+v", s)
	}
}

func TestKhaltiCheck(t *testing.T) {
	top := TopUp{ID: "abc-1", AmountPaisa: 50000, GatewayID: "PIDX1"}
	cases := []struct {
		name    string
		status  int
		reply   map[string]any
		want    Outcome
		wantErr bool
	}{
		{"completed", 200, map[string]any{"pidx": "PIDX1", "total_amount": 50000, "status": "Completed", "transaction_id": "TX7"}, Paid, false},
		{"completed for less is refused", 200, map[string]any{"pidx": "PIDX1", "total_amount": 1000, "status": "Completed", "transaction_id": "TX7"}, Waiting, true},
		{"pending", 200, map[string]any{"pidx": "PIDX1", "total_amount": 50000, "status": "Pending"}, Waiting, false},
		{"expired comes as 400", 400, map[string]any{"pidx": "PIDX1", "total_amount": 50000, "status": "Expired"}, Failed, false},
		{"canceled comes as 400", 400, map[string]any{"pidx": "PIDX1", "total_amount": 50000, "status": "User canceled"}, Failed, false},
		{"garbage", 500, map[string]any{"detail": "oops"}, Waiting, true},
	}
	for _, c := range cases {
		t.Run(c.name, func(t *testing.T) {
			got, ref, err := khaltiServer(t, c.status, c.reply).Check(context.Background(), top, false)
			if got != c.want || (err != nil) != c.wantErr {
				t.Fatalf("Check = %v, %v; want %v, error %v", got, err, c.want, c.wantErr)
			}
			if got == Paid && ref != "TX7" {
				t.Fatalf("reference = %q", ref)
			}
		})
	}
}
