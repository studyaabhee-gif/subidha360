package payout

import (
	"context"
	"errors"
	"fmt"
	"strings"
	"time"

	"go.mongodb.org/mongo-driver/v2/bson"
	"go.mongodb.org/mongo-driver/v2/mongo"

	"subidha360/backend/internal/apperr"
	"subidha360/backend/internal/catalog"
	"subidha360/backend/internal/job"
	"subidha360/backend/internal/wallet"
)

// VATRate is Nepal's VAT, 13%. The service fee is VAT-inclusive, so the VAT
// is the part of the fee that 13/113 gives.
const (
	vatNumerator   = 13
	vatDenominator = 113
)

// Company is who issues the receipt, from the site settings.
type Company struct {
	Name           string `json:"name"`
	PAN            string `json:"pan"`
	RegistrationNo string `json:"registration_no"`
	Address        string `json:"address"`
	Email          string `json:"email"`
	VATRegistered  bool   `json:"vat_registered"`
}

// Receipt is a record of what moved for one job, worked out from the ledger,
// so it always matches the money. The customer's copy shows what they paid
// and got back; the provider's copy is also the invoice for the service fee.
type Receipt struct {
	Number      string    `json:"number"`
	IssuedAt    time.Time `json:"issued_at"`
	Role        string    `json:"role"`
	Company     Company   `json:"company"`
	JobID       string    `json:"job_id"`
	CategoryID  int       `json:"category_id"`
	Description string    `json:"description"`
	Customer    string    `json:"customer"`
	Provider    string    `json:"provider"`

	PaidPaisa     int64 `json:"paid_paisa"`
	RefundedPaisa int64 `json:"refunded_paisa"`
	// ProviderPaisa is what the provider received after the service fee.
	ProviderPaisa int64 `json:"provider_paisa"`

	// The provider's copy only: the fee, and its VAT when the company is
	// registered for VAT.
	FeePaisa      int64 `json:"fee_paisa,omitempty"`
	FeeExVATPaisa int64 `json:"fee_ex_vat_paisa,omitempty"`
	VATPaisa      int64 `json:"vat_paisa,omitempty"`
}

// ReceiptNumber is short and stable, so a receipt reads the same every time
// it is opened.
func ReceiptNumber(jobID string) string {
	short := strings.ToUpper(strings.ReplaceAll(jobID, "-", ""))
	if len(short) > 10 {
		short = short[:10]
	}
	return "S360-" + short
}

// SplitVAT splits a VAT-inclusive amount into the amount before VAT and the
// VAT, rounding the VAT to the nearest paisa.
func SplitVAT(gross int64) (net, vat int64) {
	vat = (gross*vatNumerator + vatDenominator/2) / vatDenominator
	return gross - vat, vat
}

// Receipt builds the receipt for a settled job, for its customer or provider.
func (s *Service) Receipt(ctx context.Context, viewerID, jobID string) (*Receipt, error) {
	var j job.Job
	err := s.jobs.FindOne(ctx, bson.M{"_id": jobID, "$or": bson.A{
		bson.M{"seeker_id": viewerID}, bson.M{"provider_id": viewerID},
	}}).Decode(&j)
	if errors.Is(err, mongo.ErrNoDocuments) {
		return nil, apperr.NotFound("job_not_found", "job not found")
	}
	if err != nil {
		return nil, fmt.Errorf("load job: %w", err)
	}

	cur, err := s.entries.Find(ctx, bson.M{"reference_job_id": jobID})
	if err != nil {
		return nil, fmt.Errorf("find job entries: %w", err)
	}
	var entries []wallet.Entry
	if err := cur.All(ctx, &entries); err != nil {
		return nil, fmt.Errorf("read job entries: %w", err)
	}
	r := &Receipt{JobID: j.ID, CategoryID: j.CategoryID, Description: j.Description}
	settled := false
	var last time.Time
	for _, e := range entries {
		switch {
		case e.TransactionType == wallet.TypeEscrowHold && e.AccountID == wallet.UserAccount(j.SeekerID):
			r.PaidPaisa -= e.Amount
		case e.TransactionType == wallet.TypeEscrowRefund && e.AccountID == wallet.UserAccount(j.SeekerID):
			r.RefundedPaisa += e.Amount
			settled = true
		case e.TransactionType == wallet.TypePayout && j.ProviderID != "" && e.AccountID == wallet.UserAccount(j.ProviderID):
			r.ProviderPaisa += e.Amount
			settled = true
		case e.TransactionType == wallet.TypeCommission && e.AccountID == wallet.AccountCommission:
			r.FeePaisa += e.Amount
		default:
			continue
		}
		if e.CreatedAt.After(last) {
			last = e.CreatedAt
		}
	}
	if !settled {
		return nil, apperr.Conflict("not_settled", "a receipt is ready once the payment is released or refunded")
	}

	ids := []string{j.SeekerID}
	if j.ProviderID != "" {
		ids = append(ids, j.ProviderID)
	}
	names, err := s.users.Names(ctx, ids)
	if err != nil {
		return nil, err
	}
	r.Customer, r.Provider = names[j.SeekerID], names[j.ProviderID]

	settings := catalog.CurrentSettings()
	r.Company = Company{
		Name: settings.CompanyName, PAN: settings.PAN, RegistrationNo: settings.RegistrationNo,
		Address: settings.Address, Email: settings.Email, VATRegistered: settings.VATRegistered,
	}
	r.Number = ReceiptNumber(j.ID)
	r.IssuedAt = last
	if j.CompletedAt != nil && j.CompletedAt.After(last) {
		r.IssuedAt = *j.CompletedAt
	}
	if viewerID == j.SeekerID {
		r.Role = "customer"
		// The fee is between the provider and Subidha360; the customer's copy
		// shows only their own money.
		r.FeePaisa = 0
	} else {
		r.Role = "provider"
		if r.Company.VATRegistered {
			r.FeeExVATPaisa, r.VATPaisa = SplitVAT(r.FeePaisa)
		}
	}
	return r, nil
}
