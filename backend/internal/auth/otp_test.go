package auth

import (
	"context"
	"errors"
	"net/http"
	"testing"
	"time"

	"github.com/alicebob/miniredis/v2"
	"github.com/redis/go-redis/v9"

	"subidha360/backend/internal/apperr"
)

type failingSMS struct {
	err   error
	calls int
}

func (f *failingSMS) Send(context.Context, string, string) error {
	f.calls++
	return f.err
}

func TestFailedSMSAllowsAnImmediateRetry(t *testing.T) {
	mr := miniredis.RunT(t)
	rdb := redis.NewClient(&redis.Options{Addr: mr.Addr()})
	t.Cleanup(func() { rdb.Close() })
	sms := &failingSMS{err: errors.New("gateway down")}
	o := &otps{rdb: rdb, sms: sms, secret: []byte("secret"), ttl: time.Minute}
	const phone = "+9779812345678"
	ctx := context.Background()

	err := o.request(ctx, phone, "10.0.0.1")

	var e *apperr.Error
	if !errors.As(err, &e) || e.Status != http.StatusServiceUnavailable {
		t.Fatalf("err = %v", err)
	}
	if mr.Exists(otpKey(phone)) {
		t.Fatal("an undelivered code must not stay valid")
	}

	sms.err = nil
	if err := o.request(ctx, phone, "10.0.0.1"); err != nil {
		t.Fatalf("user should be able to retry straight away: %v", err)
	}
	if sms.calls != 2 {
		t.Fatalf("calls = %d", sms.calls)
	}
}

type countingSMS struct{ sent int }

func (c *countingSMS) Send(context.Context, string, string) error {
	c.sent++
	return nil
}

func TestCodeLimitsCapTheSMSBill(t *testing.T) {
	mr := miniredis.RunT(t)
	rdb := redis.NewClient(&redis.Options{Addr: mr.Addr()})
	t.Cleanup(func() { rdb.Close() })
	sms := &countingSMS{}
	now := time.Date(2026, 12, 8, 10, 0, 0, 0, time.UTC)
	o := &otps{rdb: rdb, sms: sms, secret: []byte("secret"), ttl: time.Minute,
		limits: OTPLimits{PerIPHour: 3, PerPhoneDay: 2, PerDay: 5}, now: func() time.Time { return now }}
	ctx := context.Background()
	code := func(err error) string {
		var e *apperr.Error
		if errors.As(err, &e) {
			return e.Code
		}
		return ""
	}

	// One network asking for codes for many numbers is stopped.
	for i, phone := range []string{"+9779800000001", "+9779800000002", "+9779800000003"} {
		if err := o.request(ctx, phone, "10.0.0.1"); err != nil {
			t.Fatalf("request %d: %v", i, err)
		}
	}
	if got := code(o.request(ctx, "+9779800000004", "10.0.0.1")); got != "otp_ip_limit" {
		t.Fatalf("4th number from one address = %q", got)
	}

	// One number gets a few codes a day, from any network.
	mr.FastForward(time.Minute)
	if err := o.request(ctx, "+9779800000001", "10.0.0.2"); err != nil {
		t.Fatal(err)
	}
	mr.FastForward(time.Minute)
	if got := code(o.request(ctx, "+9779800000001", "10.0.0.3")); got != "otp_phone_limit" {
		t.Fatalf("3rd code for one number = %q", got)
	}

	// The daily ceiling pauses logins for everyone, so the bill has a limit.
	if err := o.request(ctx, "+9779800000005", "10.0.0.4"); err != nil {
		t.Fatal(err)
	}
	if got := code(o.request(ctx, "+9779800000006", "10.0.0.5")); got != "otp_paused" {
		t.Fatalf("over the daily ceiling = %q", got)
	}
	if sms.sent != 5 {
		t.Fatalf("sent = %d, want 5", sms.sent)
	}
}
