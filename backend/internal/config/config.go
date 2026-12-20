// Package config loads runtime configuration from environment variables.
package config

import (
	"errors"
	"fmt"
	"os"
	"strconv"
	"strings"
	"time"
)

const EnvDevelopment = "development"

type Config struct {
	Env       string
	HTTPAddr  string
	MongoURI  string
	MongoDB   string
	RedisAddr string
	// RedisURL takes priority over RedisAddr, for hosted Redis that needs a
	// password and TLS (rediss://).
	RedisURL   string
	JWTSecret  string
	AccessTTL  time.Duration
	RefreshTTL time.Duration
	OTPTTL     time.Duration
	// BidWindow is how long a job waits for bids before it escalates.
	BidWindow time.Duration
	// SelectionWindow is how long after the first bid a seeker has to pick one.
	SelectionWindow time.Duration
	// AutoReleaseAfter is how long after the first completion confirmation
	// escrow is released, unless a dispute is raised.
	AutoReleaseAfter time.Duration
	// EscrowReviewWindow is how long admins have to decide a seeker's mid-work
	// cancellation before the default split applies.
	EscrowReviewWindow time.Duration
	// WarrantyDays is how long after completion a seeker can claim on the
	// service guarantee.
	WarrantyDays int
	// EscalationMeters is how far past a provider's service area an escalated
	// broadcast reaches.
	EscalationMeters float64
	// CommissionBPS is the platform commission in basis points (1000 = 10%).
	CommissionBPS int64
	// FCMProjectID and FCMCredentialsFile enable real push. Without them,
	// pushes are only logged.
	FCMProjectID       string
	FCMCredentialsFile string
	// SparrowToken and SparrowFrom enable real SMS. Without them, messages,
	// including login codes, are only logged.
	SparrowToken string
	SparrowFrom  string
	// TrustProxy reads visitor addresses from X-Forwarded-For. Turn it on
	// only behind a proxy that sets that header, such as the Caddy setup in
	// deploy/.
	TrustProxy bool
	// Login-code limits. Every code is a paid SMS, so these stop anyone from
	// running up the bill by asking for codes for many numbers. Zero means no
	// limit. OTPPerIPHour is generous because many people on mobile data
	// share one address.
	OTPPerIPHour   int
	OTPPerPhoneDay int
	OTPPerDay      int
	// SiteURL is the public address, such as https://subidha360.com, used in
	// the sitemap.
	SiteURL string
	// TranslateEnabled turns on chat translation through Google Cloud
	// Translation, signing in with the Firebase service account. The API must
	// be enabled, with billing, on the same Google Cloud project.
	TranslateEnabled bool
	// TurnURLs, TurnUsername and TurnPassword name a TURN relay for in-app
	// calls, for phones on networks that block direct connections. Without
	// one, calls use public STUN only.
	TurnURLs     []string
	TurnUsername string
	TurnPassword string
	// WebOrigins are extra web addresses, such as a Netlify preview, whose
	// pages may open a live connection. The SITE_URL host is always allowed.
	WebOrigins []string
	// eSewa: the merchant product code and secret key. In development, when
	// unset, eSewa's public test merchant is used. EsewaLive sends payers
	// to the real eSewa instead of its test site.
	EsewaProductCode string
	EsewaSecretKey   string
	EsewaLive        bool
	// Khalti: the live or test secret key. Khalti is offered only when set.
	KhaltiSecretKey string
	KhaltiLive      bool
	// APIURL is this server's public address, for links the payment
	// gateways send payers back to. Empty means the address each request
	// came in on.
	APIURL string
	// AppURL is the web app, where website payers land after paying.
	// Defaults to SITE_URL, or the local web server in development.
	AppURL string
	// Files: where photos, ID documents, chat files and job videos are kept.
	// With FILES_S3_ENDPOINT set they go to S3-compatible storage, such as
	// Cloudflare R2; with FILES_DIR, to a folder on this server; with
	// neither, in the database, as before. Files already in the database are
	// moved out in the background once a store is set up.
	FilesS3Endpoint  string
	FilesS3Bucket    string
	FilesS3AccessKey string
	FilesS3SecretKey string
	FilesS3Region    string
	FilesDir         string
	// GoogleClientIDs turns on signing in with Google. The first is the web
	// client ID, which the apps also use to ask Google for an ID token; the
	// rest are the Android and iPhone client IDs.
	GoogleClientIDs []string
	// AppleClientIDs turns on signing in with Apple: the iPhone app's
	// bundle ID, and a services ID for the website.
	AppleClientIDs []string
	// DBLimitBytes is the database size the admin storage panel warns about
	// as it gets near. DB_LIMIT_GB, default 10.
	DBLimitBytes int64
}

// Load reads configuration. APP_ENV must be set explicitly because development
// mode logs OTP codes and exposes a wallet top-up endpoint.
func Load() (Config, error) {
	c := Config{
		Env:                os.Getenv("APP_ENV"),
		HTTPAddr:           get("HTTP_ADDR", ":8080"),
		MongoURI:           get("MONGO_URI", "mongodb://localhost:27017/?replicaSet=rs0"),
		MongoDB:            get("MONGO_DB", "subidha360"),
		RedisAddr:          get("REDIS_ADDR", "localhost:6379"),
		RedisURL:           os.Getenv("REDIS_URL"),
		JWTSecret:          os.Getenv("JWT_SECRET"),
		AccessTTL:          15 * time.Minute,
		RefreshTTL:         30 * 24 * time.Hour,
		OTPTTL:             5 * time.Minute,
		BidWindow:          5 * time.Minute,
		SelectionWindow:    24 * time.Hour,
		AutoReleaseAfter:   72 * time.Hour,
		EscrowReviewWindow: 72 * time.Hour,
		WarrantyDays:       30,
		EscalationMeters:   5000,
		CommissionBPS:      1000,
		FCMProjectID:       os.Getenv("FCM_PROJECT_ID"),
		FCMCredentialsFile: os.Getenv("FCM_CREDENTIALS_FILE"),
		SparrowToken:       os.Getenv("SPARROW_TOKEN"),
		SparrowFrom:        os.Getenv("SPARROW_FROM"),
		TrustProxy:         os.Getenv("TRUST_PROXY") == "1",
		SiteURL:            os.Getenv("SITE_URL"),
		TranslateEnabled:   os.Getenv("TRANSLATE_ENABLED") == "1",
		TurnUsername:       os.Getenv("TURN_USERNAME"),
		TurnPassword:       os.Getenv("TURN_PASSWORD"),
		EsewaProductCode:   os.Getenv("ESEWA_PRODUCT_CODE"),
		EsewaSecretKey:     os.Getenv("ESEWA_SECRET_KEY"),
		EsewaLive:          os.Getenv("ESEWA_LIVE") == "1",
		KhaltiSecretKey:    os.Getenv("KHALTI_SECRET_KEY"),
		KhaltiLive:         os.Getenv("KHALTI_LIVE") == "1",
		APIURL:             os.Getenv("API_URL"),
		AppURL:             os.Getenv("APP_URL"),
		FilesS3Endpoint:    os.Getenv("FILES_S3_ENDPOINT"),
		FilesS3Bucket:      os.Getenv("FILES_S3_BUCKET"),
		FilesS3AccessKey:   os.Getenv("FILES_S3_ACCESS_KEY"),
		FilesS3SecretKey:   os.Getenv("FILES_S3_SECRET_KEY"),
		FilesS3Region:      get("FILES_S3_REGION", "auto"),
		FilesDir:           os.Getenv("FILES_DIR"),
	}

	if (c.FCMProjectID == "") != (c.FCMCredentialsFile == "") {
		return c, errors.New("FCM_PROJECT_ID and FCM_CREDENTIALS_FILE must be set together")
	}
	if (c.SparrowToken == "") != (c.SparrowFrom == "") {
		return c, errors.New("SPARROW_TOKEN and SPARROW_FROM must be set together")
	}
	c.WebOrigins = list(os.Getenv("WEB_ORIGINS"))
	c.TurnURLs = list(os.Getenv("TURN_URLS"))
	c.GoogleClientIDs = list(os.Getenv("GOOGLE_CLIENT_IDS"))
	c.AppleClientIDs = list(os.Getenv("APPLE_CLIENT_IDS"))
	if c.TranslateEnabled && c.FCMCredentialsFile == "" {
		return c, errors.New("TRANSLATE_ENABLED needs FCM_PROJECT_ID and FCM_CREDENTIALS_FILE, whose service account it uses")
	}
	if (c.EsewaProductCode == "") != (c.EsewaSecretKey == "") {
		return c, errors.New("ESEWA_PRODUCT_CODE and ESEWA_SECRET_KEY must be set together")
	}
	if c.EsewaLive && c.EsewaProductCode == "" {
		return c, errors.New("ESEWA_LIVE needs ESEWA_PRODUCT_CODE and ESEWA_SECRET_KEY")
	}
	if c.KhaltiLive && c.KhaltiSecretKey == "" {
		return c, errors.New("KHALTI_LIVE needs KHALTI_SECRET_KEY")
	}
	if c.FilesS3Endpoint != "" && (c.FilesS3Bucket == "" || c.FilesS3AccessKey == "" || c.FilesS3SecretKey == "") {
		return c, errors.New("FILES_S3_ENDPOINT needs FILES_S3_BUCKET, FILES_S3_ACCESS_KEY and FILES_S3_SECRET_KEY")
	}
	if c.FilesS3Endpoint != "" && c.FilesDir != "" {
		return c, errors.New("set FILES_S3_ENDPOINT or FILES_DIR, not both")
	}
	if c.Env == "" {
		return c, errors.New("APP_ENV is required")
	}
	if c.Env != EnvDevelopment {
		return c, fmt.Errorf("APP_ENV=%q is not supported yet: live payments have not been tried end to end", c.Env)
	}
	if c.EsewaProductCode == "" {
		// Development uses eSewa's public test merchant, which moves no money.
		c.EsewaProductCode, c.EsewaSecretKey = "EPAYTEST", "8gBm/:&EnhH.1/q"
	}
	if c.AppURL == "" {
		c.AppURL = c.SiteURL
	}
	if c.AppURL == "" {
		c.AppURL = "http://localhost:5050"
	}
	if len(c.JWTSecret) < 32 {
		return c, errors.New("JWT_SECRET must be at least 32 characters")
	}

	var err error
	if c.BidWindow, err = duration("BID_WINDOW", c.BidWindow); err != nil {
		return c, err
	}
	if c.SelectionWindow, err = duration("SELECTION_WINDOW", c.SelectionWindow); err != nil {
		return c, err
	}
	if c.AutoReleaseAfter, err = duration("AUTO_RELEASE_AFTER", c.AutoReleaseAfter); err != nil {
		return c, err
	}
	if c.EscrowReviewWindow, err = duration("ESCROW_REVIEW_WINDOW", c.EscrowReviewWindow); err != nil {
		return c, err
	}
	if v := os.Getenv("ESCALATION_METERS"); v != "" {
		if c.EscalationMeters, err = strconv.ParseFloat(v, 64); err != nil {
			return c, fmt.Errorf("ESCALATION_METERS: %w", err)
		}
	}
	if v := os.Getenv("COMMISSION_BPS"); v != "" {
		if c.CommissionBPS, err = strconv.ParseInt(v, 10, 64); err != nil {
			return c, fmt.Errorf("COMMISSION_BPS: %w", err)
		}
	}
	if c.CommissionBPS < 0 || c.CommissionBPS > 10000 {
		return c, errors.New("COMMISSION_BPS must be between 0 and 10000")
	}
	if c.OTPPerIPHour, err = count("OTP_PER_IP_HOUR", 20); err != nil {
		return c, err
	}
	if c.OTPPerPhoneDay, err = count("OTP_PER_PHONE_DAY", 5); err != nil {
		return c, err
	}
	if c.OTPPerDay, err = count("OTP_PER_DAY", 2000); err != nil {
		return c, err
	}
	gb, err := count("DB_LIMIT_GB", 10)
	if err != nil {
		return c, err
	}
	c.DBLimitBytes = int64(gb) << 30
	return c, nil
}

// list splits a comma-separated setting, dropping blanks.
func list(v string) []string {
	var out []string
	for _, s := range strings.Split(v, ",") {
		if s = strings.TrimSpace(s); s != "" {
			out = append(out, s)
		}
	}
	return out
}

func get(key, fallback string) string {
	if v := os.Getenv(key); v != "" {
		return v
	}
	return fallback
}

// count reads a whole number of zero or more; 0 turns a limit off.
func count(key string, fallback int) (int, error) {
	v := os.Getenv(key)
	if v == "" {
		return fallback, nil
	}
	n, err := strconv.Atoi(v)
	if err != nil || n < 0 {
		return 0, fmt.Errorf("%s must be a whole number, 0 or more", key)
	}
	return n, nil
}

func duration(key string, fallback time.Duration) (time.Duration, error) {
	v := os.Getenv(key)
	if v == "" {
		return fallback, nil
	}
	d, err := time.ParseDuration(v)
	if err != nil {
		return 0, fmt.Errorf("%s: %w", key, err)
	}
	return d, nil
}
