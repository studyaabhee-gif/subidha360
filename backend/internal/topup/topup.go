// Package topup adds money to wallets through eSewa and Khalti.
//
// A top-up is recorded as pending, the payer is sent to the gateway's own
// page, and the wallet is credited only after the server has asked the
// gateway itself that the payment went through. Whatever the browser brings
// back is never trusted on its own. Crediting and marking the top-up paid
// happen in one transaction, so a top-up can never be credited twice.
package topup

import (
	"context"
	"errors"
	"fmt"
	"log/slog"
	"net/url"
	"strings"
	"time"

	"github.com/google/uuid"
	"go.mongodb.org/mongo-driver/v2/bson"
	"go.mongodb.org/mongo-driver/v2/mongo"
	"go.mongodb.org/mongo-driver/v2/mongo/options"

	"subidha360/backend/internal/apperr"
	"subidha360/backend/internal/platform/mongodb"
	"subidha360/backend/internal/user"
	"subidha360/backend/internal/wallet"
)

// Limits on one top-up. Khalti takes nothing under Rs 10.
const (
	MinPaisa int64 = 10 * 100
	MaxPaisa int64 = 100_000 * 100
)

// Statuses of a top-up.
const (
	StatusPending = "pending"
	StatusPaid    = "paid"
	StatusFailed  = "failed"
)

// Where the payer started: the phone app, or the website (anything else).
const ClientApp = "app"

// recheckAfter is how long a pending top-up waits before the app's polling
// asks the gateway again, so a payer who never comes back still gets their
// money, without asking the gateway on every poll.
const recheckAfter = 15 * time.Second

// abandonedAfter is when a payment that never started is given up on. Both
// gateways close their payment pages well within an hour.
const abandonedAfter = time.Hour

// TopUp is one attempt to add money through a gateway.
type TopUp struct {
	ID          string `bson:"_id" json:"id"`
	UserID      string `bson:"user_id" json:"-"`
	Method      string `bson:"method" json:"method"`
	AmountPaisa int64  `bson:"amount_paisa" json:"amount_paisa"`
	Status      string `bson:"status" json:"status"`
	// Client is ClientApp when the payer started in the phone app.
	Client string `bson:"client,omitempty" json:"-"`
	// GatewayID is the gateway's own name for the payment: Khalti's pidx.
	GatewayID string `bson:"gateway_id,omitempty" json:"-"`
	// PayURL is where the gateway wants the payer sent, for gateways that
	// give one.
	PayURL string `bson:"pay_url,omitempty" json:"-"`
	// Reference is the gateway's receipt number once paid.
	Reference   string     `bson:"reference,omitempty" json:"reference,omitempty"`
	CreatedAt   time.Time  `bson:"created_at" json:"created_at"`
	CheckedAt   time.Time  `bson:"checked_at" json:"-"`
	CompletedAt *time.Time `bson:"completed_at,omitempty" json:"completed_at,omitempty"`
}

// Payer is who is paying, for gateways that show it on their page.
type Payer struct {
	Name  string
	Phone string
}

// Started says how to send the payer to the gateway: a link, or a form the
// browser must post.
type Started struct {
	GatewayID string
	URL       string
	Form      *Form
}

// Form is an HTML form posted to the gateway.
type Form struct {
	Action string
	Fields [][2]string
}

// Outcome is what the gateway says happened to a payment.
type Outcome int

const (
	// Waiting means not paid yet, or the gateway cannot say.
	Waiting Outcome = iota
	Paid
	// Failed means it will never be paid: cancelled, expired or refunded.
	Failed
)

// Gateway is one payment service.
type Gateway interface {
	Method() string
	// Start opens a payment. returnURL is where the gateway sends the payer
	// afterwards, paid or not.
	Start(ctx context.Context, t TopUp, payer Payer, returnURL string) (Started, error)
	// Check asks the gateway what happened to t. gaveUp is true when the
	// gateway has sent the payer back saying it did not go through. It
	// returns the gateway's receipt number when paid.
	Check(ctx context.Context, t TopUp, gaveUp bool) (Outcome, string, error)
}

type Service struct {
	client   *mongo.Client
	topUps   *mongo.Collection
	ledger   *wallet.Ledger
	users    *user.Repo
	gateways map[string]Gateway
	order    []string
	// apiURL is this server's public address, for gateway return links.
	// Empty means work it out from each request.
	apiURL string
	// appURL is the web app, where payers land after paying.
	appURL string
}

func NewService(client *mongo.Client, db *mongo.Database, ledger *wallet.Ledger, users *user.Repo, apiURL, appURL string, gateways ...Gateway) *Service {
	s := &Service{
		client:   client,
		topUps:   db.Collection(mongodb.TopUps),
		ledger:   ledger,
		users:    users,
		gateways: map[string]Gateway{},
		apiURL:   strings.TrimRight(apiURL, "/"),
		appURL:   strings.TrimRight(appURL, "/"),
	}
	for _, g := range gateways {
		s.gateways[g.Method()] = g
		s.order = append(s.order, g.Method())
	}
	return s
}

// Methods lists the gateways that are switched on, in the order to offer them.
func (s *Service) Methods() []string { return append([]string{}, s.order...) }

// Begin records a pending top-up and opens the payment at the gateway.
func (s *Service) Begin(ctx context.Context, userID, method string, amount int64, client, apiBase string) (*TopUp, error) {
	g, ok := s.gateways[method]
	if !ok {
		return nil, apperr.BadRequest("unknown_method", "that payment method is not available")
	}
	if amount < MinPaisa || amount > MaxPaisa {
		return nil, apperr.BadRequest("invalid_amount", fmt.Sprintf("add between Rs %d and Rs %d", MinPaisa/100, MaxPaisa/100))
	}
	// Whole rupees only, so the amount reads the same at every gateway.
	if amount%100 != 0 {
		return nil, apperr.BadRequest("invalid_amount", "add a whole number of rupees")
	}
	u, err := s.users.Get(ctx, userID)
	if err != nil {
		return nil, err
	}
	now := time.Now().UTC()
	if client != ClientApp {
		client = ""
	}
	t := TopUp{
		ID:          uuid.NewString(),
		UserID:      userID,
		Method:      method,
		AmountPaisa: amount,
		Status:      StatusPending,
		Client:      client,
		CreatedAt:   now,
		CheckedAt:   now,
	}
	started, err := g.Start(ctx, t, Payer{Name: u.DisplayName, Phone: u.PhoneNumber}, s.returnURL(apiBase, t.ID))
	if err != nil {
		slog.Error("top-up start", "method", method, "err", err)
		return nil, apperr.New(502, "gateway_unavailable", method+" could not be reached. Try again in a moment.")
	}
	t.GatewayID = started.GatewayID
	t.PayURL = started.URL
	if _, err := s.topUps.InsertOne(ctx, t); err != nil {
		return nil, fmt.Errorf("save top-up: %w", err)
	}
	return &t, nil
}

func (s *Service) base(apiBase string) string {
	if s.apiURL != "" {
		return s.apiURL
	}
	return apiBase
}

func (s *Service) returnURL(apiBase, id string) string {
	return s.base(apiBase) + "/v1/pay/" + id + "/return"
}

// PayPageURL is the link the app opens to start paying.
func (s *Service) PayPageURL(apiBase, id string) string {
	return s.base(apiBase) + "/v1/pay/" + id
}

// AppURL is where a payer lands after the gateway: their wallet, told which
// top-up to show.
func (s *Service) AppURL(id string) string {
	return s.appURL + "/home?tab=wallet&top_up=" + url.QueryEscape(id)
}

func (s *Service) load(ctx context.Context, id string) (*TopUp, error) {
	var t TopUp
	err := s.topUps.FindOne(ctx, bson.M{"_id": id}).Decode(&t)
	if errors.Is(err, mongo.ErrNoDocuments) {
		return nil, apperr.NotFound("top_up_not_found", "top-up not found")
	}
	if err != nil {
		return nil, fmt.Errorf("load top-up: %w", err)
	}
	return &t, nil
}

// Get returns one of the person's own top-ups. A pending one is checked with
// the gateway again first, if it has not been checked for a while.
func (s *Service) Get(ctx context.Context, userID, id string) (*TopUp, error) {
	t, err := s.load(ctx, id)
	if err != nil {
		return nil, err
	}
	if t.UserID != userID {
		return nil, apperr.NotFound("top_up_not_found", "top-up not found")
	}
	if t.Status == StatusPending && time.Since(t.CheckedAt) >= recheckAfter {
		return s.Settle(ctx, id, false)
	}
	return t, nil
}

// Settle asks the gateway about a pending top-up and records the answer,
// crediting the wallet if it was paid. Safe to call any number of times.
// gaveUp passes on that the gateway sent the payer back unpaid.
func (s *Service) Settle(ctx context.Context, id string, gaveUp bool) (*TopUp, error) {
	t, err := s.load(ctx, id)
	if err != nil {
		return nil, err
	}
	if t.Status != StatusPending {
		return t, nil
	}
	g, ok := s.gateways[t.Method]
	if !ok {
		return t, nil
	}
	outcome, reference, err := g.Check(ctx, *t, gaveUp)
	if err != nil {
		// The gateway could not answer. Leave it pending to ask again later.
		slog.Warn("top-up check", "method", t.Method, "top_up", t.ID, "err", err)
		return t, nil
	}
	now := time.Now().UTC()
	switch outcome {
	case Paid:
		err = mongodb.Tx(ctx, s.client, func(ctx context.Context) error {
			res, err := s.topUps.UpdateOne(ctx,
				bson.M{"_id": t.ID, "status": StatusPending},
				bson.M{"$set": bson.M{"status": StatusPaid, "reference": reference, "completed_at": now, "checked_at": now}},
			)
			if err != nil {
				return err
			}
			if res.ModifiedCount == 0 {
				return nil // settled by someone else meanwhile
			}
			return s.ledger.TopUp(ctx, t.UserID, t.AmountPaisa, t.Method+"-"+t.ID)
		})
		if err != nil {
			return nil, fmt.Errorf("credit top-up: %w", err)
		}
	case Failed:
		_, err = s.topUps.UpdateOne(ctx,
			bson.M{"_id": t.ID, "status": StatusPending},
			bson.M{"$set": bson.M{"status": StatusFailed, "completed_at": now, "checked_at": now}},
		)
	default:
		_, err = s.topUps.UpdateOne(ctx, bson.M{"_id": t.ID}, bson.M{"$set": bson.M{"checked_at": now}})
	}
	if err != nil {
		return nil, fmt.Errorf("record top-up: %w", err)
	}
	return s.load(ctx, id)
}

// Recent lists the person's latest top-ups, newest first.
func (s *Service) Recent(ctx context.Context, userID string, limit int64) ([]TopUp, error) {
	cur, err := s.topUps.Find(ctx, bson.M{"user_id": userID},
		options.Find().SetSort(bson.D{{Key: "created_at", Value: -1}}).SetLimit(limit))
	if err != nil {
		return nil, fmt.Errorf("list top-ups: %w", err)
	}
	out := []TopUp{}
	if err := cur.All(ctx, &out); err != nil {
		return nil, fmt.Errorf("list top-ups: %w", err)
	}
	return out, nil
}
