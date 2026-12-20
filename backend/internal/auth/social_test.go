package auth

import (
	"context"
	"crypto/rand"
	"crypto/rsa"
	"encoding/base64"
	"encoding/json"
	"math/big"
	"net/http"
	"net/http/httptest"
	"testing"
	"time"

	"github.com/golang-jwt/jwt/v5"
)

func TestJWKSVerifier(t *testing.T) {
	key, err := rsa.GenerateKey(rand.Reader, 2048)
	if err != nil {
		t.Fatal(err)
	}
	other, _ := rsa.GenerateKey(rand.Reader, 2048)
	fetches := 0
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
		fetches++
		json.NewEncoder(w).Encode(map[string]any{"keys": []map[string]string{{
			"kid": "k1", "kty": "RSA",
			"n": base64.RawURLEncoding.EncodeToString(key.N.Bytes()),
			"e": base64.RawURLEncoding.EncodeToString(big.NewInt(int64(key.E)).Bytes()),
		}}})
	}))
	defer srv.Close()
	v := NewJWKSVerifier(srv.URL, []string{"https://accounts.google.com"}, []string{"web-client", "android-client"})

	sign := func(k *rsa.PrivateKey, kid string, c jwt.MapClaims) string {
		tok := jwt.NewWithClaims(jwt.SigningMethodRS256, c)
		tok.Header["kid"] = kid
		s, err := tok.SignedString(k)
		if err != nil {
			t.Fatal(err)
		}
		return s
	}
	good := func() jwt.MapClaims {
		return jwt.MapClaims{
			"iss": "https://accounts.google.com", "aud": "android-client", "sub": "1234",
			"email": "Asha@Example.com", "email_verified": true,
			"exp": time.Now().Add(time.Hour).Unix(),
		}
	}
	ctx := context.Background()
	id, err := v.Verify(ctx, sign(key, "k1", good()))
	if err != nil || id.Subject != "1234" || id.Email != "asha@example.com" {
		t.Fatalf("verify = %+v, %v", id, err)
	}
	// Apple sends email_verified as a string.
	c := good()
	c["email_verified"] = "false"
	if id, err := v.Verify(ctx, sign(key, "k1", c)); err != nil || id.Email != "" {
		t.Fatalf("unverified email = %+v, %v", id, err)
	}

	for name, mutate := range map[string]func(jwt.MapClaims){
		"wrong audience": func(c jwt.MapClaims) { c["aud"] = "someone-else" },
		"wrong issuer":   func(c jwt.MapClaims) { c["iss"] = "https://evil.example" },
		"expired":        func(c jwt.MapClaims) { c["exp"] = time.Now().Add(-time.Hour).Unix() },
		"no expiry":      func(c jwt.MapClaims) { delete(c, "exp") },
		"no subject":     func(c jwt.MapClaims) { delete(c, "sub") },
	} {
		c := good()
		mutate(c)
		if _, err := v.Verify(ctx, sign(key, "k1", c)); err == nil {
			t.Errorf("%s accepted", name)
		}
	}
	if _, err := v.Verify(ctx, sign(other, "k1", good())); err == nil {
		t.Error("token signed with another key accepted")
	}
	before := fetches
	if _, err := v.Verify(ctx, sign(key, "unknown", good())); err == nil {
		t.Error("unknown key accepted")
	}
	if fetches != before {
		t.Errorf("unknown key refetched within a minute: %d fetches", fetches-before)
	}
	if _, err := v.Verify(ctx, "not a token"); err == nil {
		t.Error("garbage accepted")
	}
}
