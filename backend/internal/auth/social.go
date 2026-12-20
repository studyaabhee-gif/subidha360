package auth

import (
	"context"
	"crypto/rand"
	"crypto/rsa"
	"encoding/base64"
	"encoding/hex"
	"encoding/json"
	"errors"
	"fmt"
	"math/big"
	"net/http"
	"slices"
	"strings"
	"sync"
	"time"

	"github.com/golang-jwt/jwt/v5"
	"github.com/redis/go-redis/v9"

	"subidha360/backend/internal/apperr"
	"subidha360/backend/internal/platform/httpx"
	"subidha360/backend/internal/user"
)

// Google and Apple sign-in. Accounts belong to phone numbers, so the first
// time someone signs in with Google or Apple they also confirm a phone
// number with a code once; that links the two, and from then on the button
// alone signs them in. A phone number can have one Google and one Apple
// account linked.

// linkTTL is how long someone has to confirm their phone number after
// signing in with Google or Apple for the first time.
const linkTTL = 15 * time.Minute

var (
	errSocialToken = apperr.Unauthorized("invalid_sign_in", "that sign-in did not work. Try again")
	errLinkExpired = apperr.BadRequest("link_expired", "that took too long. Sign in with Google or Apple again")
)

// Identity is a person as Google or Apple vouches for them.
type Identity struct {
	Provider string `json:"provider"`
	Subject  string `json:"subject"`
	Email    string `json:"email,omitempty"`
}

// IdentityVerifier checks an ID token from the provider's sign-in.
type IdentityVerifier interface {
	Verify(ctx context.Context, idToken string) (Identity, error)
}

// SetSocial turns on signing in with provider.
func (s *Service) SetSocial(provider string, v IdentityVerifier, appClientID string) {
	if s.social == nil {
		s.social = map[string]IdentityVerifier{}
	}
	s.social[provider] = v
	if provider == user.SocialGoogle {
		s.googleClientID = appClientID
	}
}

// SocialResult is either a signed-in user or, the first time, a link token
// to send with the phone code.
type SocialResult struct {
	User      *user.User `json:"user,omitempty"`
	Tokens    *TokenPair `json:"tokens,omitempty"`
	LinkToken string     `json:"link_token,omitempty"`
	Email     string     `json:"email,omitempty"`
}

// SocialSignIn signs in with a Google or Apple ID token.
func (s *Service) SocialSignIn(ctx context.Context, provider, idToken string) (*SocialResult, error) {
	v, ok := s.social[provider]
	if !ok {
		return nil, apperr.BadRequest("sign_in_unavailable", "that way of signing in is not set up")
	}
	id, err := v.Verify(ctx, idToken)
	if err != nil {
		return nil, errSocialToken
	}
	id.Provider = provider
	u, err := s.users.FindBySocial(ctx, user.SocialKey(provider, id.Subject))
	if err != nil {
		return nil, err
	}
	if u == nil {
		token, err := s.saveLink(ctx, id)
		if err != nil {
			return nil, err
		}
		return &SocialResult{LinkToken: token, Email: id.Email}, nil
	}
	pair, err := s.signIn(ctx, u)
	if err != nil {
		return nil, err
	}
	return &SocialResult{User: u, Tokens: &pair}, nil
}

func linkKey(token string) string { return "social:link:" + token }

func (s *Service) saveLink(ctx context.Context, id Identity) (string, error) {
	b := make([]byte, 24)
	if _, err := rand.Read(b); err != nil {
		return "", err
	}
	token := hex.EncodeToString(b)
	data, _ := json.Marshal(id)
	if err := s.tokens.rdb.Set(ctx, linkKey(token), data, linkTTL).Err(); err != nil {
		return "", fmt.Errorf("save link: %w", err)
	}
	return token, nil
}

func (s *Service) loadLink(ctx context.Context, token string) (*Identity, error) {
	if token == "" {
		return nil, nil
	}
	data, err := s.tokens.rdb.Get(ctx, linkKey(token)).Bytes()
	if errors.Is(err, redis.Nil) {
		return nil, errLinkExpired
	}
	if err != nil {
		return nil, fmt.Errorf("load link: %w", err)
	}
	var id Identity
	if err := json.Unmarshal(data, &id); err != nil {
		return nil, errLinkExpired
	}
	return &id, nil
}

// link attaches a Google or Apple account to the user who just confirmed
// their phone number.
func (s *Service) link(ctx context.Context, u *user.User, id *Identity, token string) error {
	l := user.SocialLogin{
		Key: user.SocialKey(id.Provider, id.Subject), Provider: id.Provider, Email: id.Email,
		LinkedAt: time.Now().UTC().Truncate(time.Millisecond),
	}
	if err := s.users.LinkSocial(ctx, u.ID, l); err != nil {
		return err
	}
	s.tokens.rdb.Del(ctx, linkKey(token))
	u.SocialLogins = append(slices.DeleteFunc(u.SocialLogins, func(o user.SocialLogin) bool {
		return o.Provider == id.Provider
	}), l)
	return nil
}

func (s *Service) handleSocialConfig(w http.ResponseWriter, _ *http.Request) {
	_, google := s.social[user.SocialGoogle]
	_, apple := s.social[user.SocialApple]
	httpx.JSON(w, http.StatusOK, map[string]any{
		"google": google, "google_client_id": s.googleClientID, "apple": apple,
	})
}

func (s *Service) handleSocialSignIn(w http.ResponseWriter, r *http.Request) {
	var req struct {
		Provider string `json:"provider"`
		IDToken  string `json:"id_token"`
	}
	if err := httpx.Decode(w, r, &req); err != nil {
		httpx.Error(w, err)
		return
	}
	res, err := s.SocialSignIn(r.Context(), req.Provider, req.IDToken)
	if err != nil {
		httpx.Error(w, err)
		return
	}
	if res.User != nil {
		s.noteSignIn(r, res.User.ID)
	}
	httpx.JSON(w, http.StatusOK, res)
}

func (s *Service) handleUnlinkSocial(w http.ResponseWriter, r *http.Request) {
	if err := s.users.UnlinkSocial(r.Context(), UserID(r.Context()), r.PathValue("provider")); err != nil {
		httpx.Error(w, err)
		return
	}
	w.WriteHeader(http.StatusNoContent)
}

// JWKSVerifier checks ID tokens signed with the keys a provider publishes,
// as Google and Apple both do.
type JWKSVerifier struct {
	url       string
	issuers   []string
	audiences []string
	client    *http.Client

	mu      sync.Mutex
	keys    map[string]*rsa.PublicKey
	fetched time.Time
}

// NewGoogleVerifier accepts tokens issued to any of clientIDs: the web,
// Android and iPhone app clients.
func NewGoogleVerifier(clientIDs []string) *JWKSVerifier {
	return NewJWKSVerifier("https://www.googleapis.com/oauth2/v3/certs",
		[]string{"https://accounts.google.com", "accounts.google.com"}, clientIDs)
}

// NewAppleVerifier accepts tokens issued to any of clientIDs: the app's
// bundle ID, and the services ID for the website.
func NewAppleVerifier(clientIDs []string) *JWKSVerifier {
	return NewJWKSVerifier("https://appleid.apple.com/auth/keys", []string{"https://appleid.apple.com"}, clientIDs)
}

func NewJWKSVerifier(url string, issuers, audiences []string) *JWKSVerifier {
	return &JWKSVerifier{url: url, issuers: issuers, audiences: audiences, client: &http.Client{Timeout: 10 * time.Second}}
}

type idClaims struct {
	Email         string `json:"email"`
	EmailVerified any    `json:"email_verified"`
	jwt.RegisteredClaims
}

func (v *JWKSVerifier) Verify(ctx context.Context, idToken string) (Identity, error) {
	var c idClaims
	_, err := jwt.ParseWithClaims(idToken, &c, func(t *jwt.Token) (any, error) {
		kid, _ := t.Header["kid"].(string)
		return v.key(ctx, kid)
	}, jwt.WithValidMethods([]string{"RS256"}), jwt.WithExpirationRequired(), jwt.WithLeeway(time.Minute))
	if err != nil {
		return Identity{}, err
	}
	if !slices.Contains(v.issuers, c.Issuer) {
		return Identity{}, fmt.Errorf("issuer %q", c.Issuer)
	}
	if !slices.ContainsFunc(c.Audience, func(a string) bool { return slices.Contains(v.audiences, a) }) {
		return Identity{}, fmt.Errorf("audience %v", c.Audience)
	}
	if c.Subject == "" {
		return Identity{}, errors.New("no subject")
	}
	id := Identity{Subject: c.Subject}
	// Google sends a boolean, Apple a string.
	if c.EmailVerified == true || c.EmailVerified == "true" {
		id.Email = strings.ToLower(c.Email)
	}
	return id, nil
}

// key returns a signing key, fetching the provider's keys when one is
// missing. Providers rotate keys, but not more often than hourly.
func (v *JWKSVerifier) key(ctx context.Context, kid string) (*rsa.PublicKey, error) {
	v.mu.Lock()
	defer v.mu.Unlock()
	if k, ok := v.keys[kid]; ok && time.Since(v.fetched) < 24*time.Hour {
		return k, nil
	}
	if time.Since(v.fetched) > time.Minute || v.keys == nil {
		keys, err := v.fetch(ctx)
		if err != nil {
			return nil, err
		}
		v.keys, v.fetched = keys, time.Now()
	}
	if k, ok := v.keys[kid]; ok {
		return k, nil
	}
	return nil, fmt.Errorf("unknown key %q", kid)
}

func (v *JWKSVerifier) fetch(ctx context.Context) (map[string]*rsa.PublicKey, error) {
	req, err := http.NewRequestWithContext(ctx, http.MethodGet, v.url, nil)
	if err != nil {
		return nil, err
	}
	res, err := v.client.Do(req)
	if err != nil {
		return nil, fmt.Errorf("fetch keys: %w", err)
	}
	defer res.Body.Close()
	if res.StatusCode != http.StatusOK {
		return nil, fmt.Errorf("fetch keys: status %d", res.StatusCode)
	}
	var set struct {
		Keys []struct {
			Kid string `json:"kid"`
			Kty string `json:"kty"`
			N   string `json:"n"`
			E   string `json:"e"`
		} `json:"keys"`
	}
	if err := json.NewDecoder(res.Body).Decode(&set); err != nil {
		return nil, fmt.Errorf("read keys: %w", err)
	}
	keys := map[string]*rsa.PublicKey{}
	for _, k := range set.Keys {
		if k.Kty != "RSA" {
			continue
		}
		n, err1 := base64.RawURLEncoding.DecodeString(k.N)
		e, err2 := base64.RawURLEncoding.DecodeString(k.E)
		if err1 != nil || err2 != nil {
			continue
		}
		keys[k.Kid] = &rsa.PublicKey{N: new(big.Int).SetBytes(n), E: int(new(big.Int).SetBytes(e).Int64())}
	}
	return keys, nil
}
