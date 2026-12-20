package app_test

import (
	"context"
	"errors"
	"fmt"
	"strings"
	"testing"

	"subidha360/backend/internal/app"
	"subidha360/backend/internal/auth"
)

// fakeVerifier accepts tokens of the form "ok:<subject>:<email>".
type fakeVerifier struct{}

func (fakeVerifier) Verify(_ context.Context, token string) (auth.Identity, error) {
	parts := strings.Split(token, ":")
	if len(parts) != 3 || parts[0] != "ok" {
		return auth.Identity{}, errors.New("bad token")
	}
	return auth.Identity{Subject: parts[1], Email: parts[2]}, nil
}

func TestSocialSignIn(t *testing.T) {
	h := newHarness(t, func(d *app.Deps) {
		d.Social = map[string]auth.IdentityVerifier{"google": fakeVerifier{}, "apple": fakeVerifier{}}
	})
	cfg := h.must(200, "GET", "/v1/auth/social", "", nil)
	if cfg["google"] != true || cfg["apple"] != true {
		t.Fatalf("config = %v", cfg)
	}
	social := func(provider, token string) map[string]any {
		t.Helper()
		return h.must(200, "POST", "/v1/auth/social", "", map[string]string{"provider": provider, "id_token": token})
	}
	h.must(401, "POST", "/v1/auth/social", "", map[string]string{"provider": "google", "id_token": "forged"})
	h.must(400, "POST", "/v1/auth/social", "", map[string]string{"provider": "facebook", "id_token": "ok:1:a@b.c"})

	// An existing account, signing in with Google for the first time.
	existing := h.login()
	h.clearCooldown(existing.phone)
	first := social("google", "ok:g-1:asha@example.com")
	link, _ := first["link_token"].(string)
	if link == "" || first["tokens"] != nil || first["email"] != "asha@example.com" {
		t.Fatalf("first sign-in = %v", first)
	}
	h.must(204, "POST", "/v1/auth/otp/request", "", map[string]string{"phone": existing.phone})
	code := h.sms.code(existing.phone)
	h.must(400, "POST", "/v1/auth/otp/verify", "", map[string]string{"phone": existing.phone, "code": code, "link_token": "made-up"})
	// The bad link did not use the code up.
	linked := h.must(200, "POST", "/v1/auth/otp/verify", "", map[string]string{"phone": existing.phone, "code": code, "link_token": link})
	u := linked["user"].(map[string]any)
	logins, _ := u["social_logins"].([]any)
	if u["id"] != existing.id || len(logins) != 1 || logins[0].(map[string]any)["provider"] != "google" {
		t.Fatalf("linked user = %v", u)
	}
	if _, ok := logins[0].(map[string]any)["key"]; ok {
		t.Fatal("social key sent to the app")
	}

	// Now the button alone signs in to the same account.
	again := social("google", "ok:g-1:asha@example.com")
	if again["user"].(map[string]any)["id"] != existing.id || again["tokens"] == nil {
		t.Fatalf("second sign-in = %v", again)
	}
	// A link token works once.
	h.clearCooldown(existing.phone)
	h.must(204, "POST", "/v1/auth/otp/request", "", map[string]string{"phone": existing.phone})
	h.must(400, "POST", "/v1/auth/otp/verify", "", map[string]string{"phone": existing.phone, "code": h.sms.code(existing.phone), "link_token": link})

	// The same Google account cannot sign in to a second phone number.
	other := h.login()
	stolen := social("google", "ok:g-1:asha@example.com")
	if stolen["link_token"] != nil {
		t.Fatalf("linked account offered a new link: %v", stolen)
	}

	// Apple works the same way and sits alongside Google; a new phone number
	// gets a new account.
	appleLink := social("apple", "ok:a-9:")["link_token"].(string)
	phone := fmt.Sprintf("+9779%09d", 900000001)
	h.must(204, "POST", "/v1/auth/otp/request", "", map[string]string{"phone": phone})
	fresh := h.must(200, "POST", "/v1/auth/otp/verify", "", map[string]string{"phone": phone, "code": h.sms.code(phone), "link_token": appleLink})
	freshUser := fresh["user"].(map[string]any)
	if freshUser["id"] == existing.id || freshUser["id"] == other.id {
		t.Fatal("apple sign-in reused an account")
	}
	freshAccess := fresh["tokens"].(map[string]any)["access_token"].(string)

	// Unlinking stops the button working; it then asks for a phone again.
	h.must(404, "DELETE", "/v1/me/social/google", freshAccess, nil)
	h.must(204, "DELETE", "/v1/me/social/google", existing.access, nil)
	if social("google", "ok:g-1:asha@example.com")["link_token"] == nil {
		t.Fatal("unlinked account still signs in")
	}

	// A suspended account cannot get in this way either.
	admin := h.admin()
	appleUser := freshUser["id"].(string)
	h.must(200, "POST", "/v1/admin/users/"+appleUser+"/suspend", admin.access, map[string]string{"reason": "test"})
	h.must(403, "POST", "/v1/auth/social", "", map[string]string{"provider": "apple", "id_token": "ok:a-9:"})
}
