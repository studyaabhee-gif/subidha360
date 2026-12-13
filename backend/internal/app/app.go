// Package app wires the modules into one HTTP server.
package app

import (
	"context"
	"fmt"
	"net/http"
	"net/url"

	"github.com/redis/go-redis/v9"
	"go.mongodb.org/mongo-driver/v2/mongo"

	"subidha360/backend/internal/account"
	"subidha360/backend/internal/admin"
	"subidha360/backend/internal/analytics"
	"subidha360/backend/internal/auth"
	"subidha360/backend/internal/bid"
	"subidha360/backend/internal/catalog"
	"subidha360/backend/internal/chat"
	"subidha360/backend/internal/config"
	"subidha360/backend/internal/job"
	"subidha360/backend/internal/notify"
	"subidha360/backend/internal/payout"
	"subidha360/backend/internal/platform/httpx"
	"subidha360/backend/internal/platform/mongodb"
	"subidha360/backend/internal/provider"
	"subidha360/backend/internal/realtime"
	"subidha360/backend/internal/review"
	"subidha360/backend/internal/safety"
	"subidha360/backend/internal/support"
	"subidha360/backend/internal/translate"
	"subidha360/backend/internal/user"
	"subidha360/backend/internal/wallet"
)

type Deps struct {
	Config config.Config
	Mongo  *mongo.Client
	Redis  *redis.Client
	SMS    auth.SMSSender
	Push   notify.Pusher
	// Translator translates chat messages. Nil means switched off.
	Translator translate.Translator
}

type App struct {
	Handler http.Handler
	Jobs    *job.Service
	Ledger  *wallet.Ledger
	Notify  *notify.Service
	Catalog *catalog.Store
	// Realtime passes live events between server instances; run it alongside
	// the server.
	Realtime *realtime.Hub
}

// New prepares the database and builds the HTTP handler.
func New(ctx context.Context, d Deps) (*App, error) {
	cfg := d.Config
	db := d.Mongo.Database(cfg.MongoDB)
	if err := mongodb.EnsureIndexes(ctx, db); err != nil {
		return nil, err
	}

	ledger := wallet.NewLedger(d.Mongo, db)
	if err := ledger.EnsureAccounts(ctx, wallet.AccountCommission, wallet.AccountGateway); err != nil {
		return nil, fmt.Errorf("seed system accounts: %w", err)
	}

	catalogStore := catalog.NewStore(db)
	if err := catalogStore.Load(ctx); err != nil {
		return nil, err
	}

	users := user.NewRepo(db)
	authSvc := auth.NewService(d.Redis, d.SMS, users, ledger, auth.Options{
		Secret:     cfg.JWTSecret,
		AccessTTL:  cfg.AccessTTL,
		RefreshTTL: cfg.RefreshTTL,
		OTPTTL:     cfg.OTPTTL,
		TrustProxy: cfg.TrustProxy,
		OTPLimits:  auth.OTPLimits{PerIPHour: cfg.OTPPerIPHour, PerPhoneDay: cfg.OTPPerPhoneDay, PerDay: cfg.OTPPerDay},
	})
	notifications := notify.NewService(db, users, d.Push, d.SMS)
	jobs := job.NewService(d.Mongo, db, users, ledger, notifications, job.Options{
		BidWindow:          cfg.BidWindow,
		SelectionWindow:    cfg.SelectionWindow,
		AutoReleaseAfter:   cfg.AutoReleaseAfter,
		EscrowReviewWindow: cfg.EscrowReviewWindow,
		WarrantyDays:       cfg.WarrantyDays,
		EscalationMeters:   cfg.EscalationMeters,
		CommissionBPS:      cfg.CommissionBPS,
		LinkSecret:         cfg.JWTSecret,
	})
	bids := bid.NewService(d.Mongo, db, jobs, ledger, users)
	jobs.SetBidCloser(bids)
	reviews := review.NewService(d.Mongo, db, jobs, users, notifications)
	safe := safety.NewService(db, jobs)
	hub := realtime.New(d.Redis, users, socketOrigins(cfg))
	safe.EnableSOS(users, d.SMS, hub)
	translator := d.Translator
	if translator == nil {
		translator = translate.Off{}
	}
	chats := chat.NewService(d.Mongo, db, jobs, users, notifications, safe, hub, translator, iceServers(cfg))
	hub.SetHandler(chats)
	if err := chats.Migrate(ctx); err != nil {
		return nil, err
	}
	supportSvc := support.NewService(d.Mongo, db, jobs, notifications, hub)
	views := analytics.NewService(db, d.Redis, cfg.TrustProxy)
	providers := provider.NewService(d.Mongo, db, users)
	payouts := payout.NewService(d.Mongo, db, ledger, users, notifications)
	admins := admin.NewService(d.Mongo, db, users, jobs, authSvc, providers, payouts, notifications, catalogStore, supportSvc, safe, views)

	mux := http.NewServeMux()
	mux.HandleFunc("GET /healthz", func(w http.ResponseWriter, r *http.Request) {
		if err := d.Mongo.Ping(r.Context(), nil); err != nil {
			httpx.JSON(w, http.StatusServiceUnavailable, map[string]string{"status": "mongo unavailable"})
			return
		}
		if err := d.Redis.Ping(r.Context()).Err(); err != nil {
			httpx.JSON(w, http.StatusServiceUnavailable, map[string]string{"status": "redis unavailable"})
			return
		}
		httpx.JSON(w, http.StatusOK, map[string]string{"status": "ok"})
	})
	authSvc.Routes(mux)
	ledger.Routes(mux, authSvc, cfg.Env == config.EnvDevelopment)
	jobs.Routes(mux, authSvc)
	bids.Routes(mux, authSvc)
	notifications.Routes(mux, authSvc)
	reviews.Routes(mux, authSvc)
	chats.Routes(mux, authSvc)
	hub.Routes(mux, authSvc)
	admins.Routes(mux, authSvc)
	providers.Routes(mux, authSvc)
	payouts.Routes(mux, authSvc)
	supportSvc.Routes(mux, authSvc)
	safe.Routes(mux, authSvc)
	views.RoutesOn(mux)
	account.NewService(d.Mongo, db, users, ledger, authSvc).Routes(mux, authSvc)
	catalog.Routes(mux)
	catalog.SEORoutes(mux, cfg.SiteURL)

	var handler http.Handler = mux
	if cfg.Env == config.EnvDevelopment {
		handler = httpx.DevCORS(mux)
	}
	handler = httpx.Observe(handler)
	return &App{Handler: handler, Jobs: jobs, Ledger: ledger, Notify: notifications, Catalog: catalogStore, Realtime: hub}, nil
}

// socketOrigins are the web pages allowed to open a live connection. Phone
// apps send no origin and need no entry.
func socketOrigins(cfg config.Config) []string {
	origins := []string{}
	if cfg.Env == config.EnvDevelopment {
		origins = append(origins, "localhost:*", "127.0.0.1:*")
	}
	if u, err := url.Parse(cfg.SiteURL); err == nil && u.Host != "" {
		origins = append(origins, u.Host, "www."+u.Host)
	}
	origins = append(origins, cfg.WebOrigins...)
	return origins
}

// iceServers help two phones find a path to each other for a call. Public
// STUN works on most home networks; a TURN relay covers the rest.
func iceServers(cfg config.Config) []chat.IceServer {
	servers := []chat.IceServer{{URLs: []string{"stun:stun.l.google.com:19302", "stun:stun1.l.google.com:19302"}}}
	if len(cfg.TurnURLs) > 0 {
		servers = append(servers, chat.IceServer{URLs: cfg.TurnURLs, Username: cfg.TurnUsername, Credential: cfg.TurnPassword})
	}
	return servers
}
