package user

import (
	"context"
	"fmt"
	"slices"
	"strings"
	"time"
	"unicode/utf8"

	"github.com/google/uuid"
	"go.mongodb.org/mongo-driver/v2/bson"

	"subidha360/backend/internal/apperr"
)

// QuoteTemplate is a bid a provider sends often, saved so the next one
// takes a tap: a name, a price, whether parts are included and a note.
type QuoteTemplate struct {
	ID    string `bson:"id" json:"id"`
	Title string `bson:"title" json:"title"`
	// CategoryID limits the template to one kind of job; 0 suits any.
	CategoryID    int       `bson:"category_id,omitempty" json:"category_id,omitempty"`
	AmountPaisa   int64     `bson:"amount_paisa" json:"amount_paisa"`
	PartsIncluded bool      `bson:"parts_included" json:"parts_included"`
	Note          string    `bson:"note,omitempty" json:"note,omitempty"`
	UpdatedAt     time.Time `bson:"updated_at" json:"updated_at"`
}

const (
	// MaxQuoteTemplates keeps the list short enough to pick from.
	MaxQuoteTemplates = 20
	maxTemplateTitle  = 40
	// MaxQuoteNote matches the longest note a bid can carry.
	MaxQuoteNote = 300
	// MaxQuotePaisa is Rs 10 lakh, far above any home job.
	MaxQuotePaisa = 100_000_000
)

// Clean checks a template and tidies its text.
func (t *QuoteTemplate) Clean(validCategory func(int) bool) error {
	t.Title = strings.TrimSpace(t.Title)
	t.Note = strings.TrimSpace(t.Note)
	if t.Title == "" || utf8.RuneCountInString(t.Title) > maxTemplateTitle {
		return apperr.BadRequest("invalid_title", "give the saved quote a name of up to 40 characters")
	}
	if t.AmountPaisa <= 0 || t.AmountPaisa > MaxQuotePaisa {
		return apperr.BadRequest("invalid_amount", "enter a price between Rs 1 and Rs 10,00,000")
	}
	if utf8.RuneCountInString(t.Note) > MaxQuoteNote {
		return apperr.BadRequest("invalid_note", "keep the note under 300 characters")
	}
	if t.CategoryID != 0 && !validCategory(t.CategoryID) {
		return apperr.BadRequest("invalid_category", "choose a valid service category")
	}
	return nil
}

var errNoTemplate = apperr.NotFound("template_not_found", "saved quote not found")

// QuoteTemplates returns a provider's templates, most recently changed first.
func (r *Repo) QuoteTemplates(ctx context.Context, id string) ([]QuoteTemplate, error) {
	u, err := r.Get(ctx, id)
	if err != nil {
		return nil, err
	}
	rows := append([]QuoteTemplate{}, u.QuoteTemplates...)
	slices.SortStableFunc(rows, func(a, b QuoteTemplate) int { return b.UpdatedAt.Compare(a.UpdatedAt) })
	return rows, nil
}

// AddQuoteTemplate saves a new template for a provider.
func (r *Repo) AddQuoteTemplate(ctx context.Context, id string, t QuoteTemplate) (*QuoteTemplate, error) {
	t.ID = uuid.NewString()
	t.UpdatedAt = time.Now().UTC()
	res, err := r.users.UpdateOne(ctx, bson.M{
		"_id": id, "has_provider_profile": true,
		fmt.Sprintf("quote_templates.%d", MaxQuoteTemplates-1): bson.M{"$exists": false},
	}, bson.M{"$push": bson.M{"quote_templates": t}})
	if err != nil {
		return nil, fmt.Errorf("add template: %w", err)
	}
	if res.MatchedCount == 0 {
		u, err := r.Get(ctx, id)
		if err != nil {
			return nil, err
		}
		if !u.HasProviderProfile {
			return nil, apperr.Conflict("no_provider_profile", "create a provider profile first")
		}
		return nil, apperr.Conflict("too_many_templates", "delete a saved quote before adding another")
	}
	return &t, nil
}

// UpdateQuoteTemplate replaces one of a provider's templates.
func (r *Repo) UpdateQuoteTemplate(ctx context.Context, id, templateID string, t QuoteTemplate) (*QuoteTemplate, error) {
	t.ID = templateID
	t.UpdatedAt = time.Now().UTC()
	res, err := r.users.UpdateOne(ctx, bson.M{"_id": id, "quote_templates.id": templateID},
		bson.M{"$set": bson.M{"quote_templates.$": t}})
	if err != nil {
		return nil, fmt.Errorf("update template: %w", err)
	}
	if res.MatchedCount == 0 {
		return nil, errNoTemplate
	}
	return &t, nil
}

// DeleteQuoteTemplate removes one of a provider's templates.
func (r *Repo) DeleteQuoteTemplate(ctx context.Context, id, templateID string) error {
	res, err := r.users.UpdateOne(ctx, bson.M{"_id": id, "quote_templates.id": templateID},
		bson.M{"$pull": bson.M{"quote_templates": bson.M{"id": templateID}}})
	if err != nil {
		return fmt.Errorf("delete template: %w", err)
	}
	if res.MatchedCount == 0 {
		return errNoTemplate
	}
	return nil
}
