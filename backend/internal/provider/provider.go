// Package provider holds what a provider manages about themselves beyond the
// basic profile: identity documents, a gallery of past work and the hours
// they take jobs.
package provider

import (
	"context"
	"errors"
	"fmt"
	"math/rand/v2"
	"net/http"
	"slices"
	"strings"
	"time"
	"unicode/utf8"

	"github.com/google/uuid"
	"go.mongodb.org/mongo-driver/v2/bson"
	"go.mongodb.org/mongo-driver/v2/mongo"
	"go.mongodb.org/mongo-driver/v2/mongo/options"

	"subidha360/backend/internal/apperr"
	"subidha360/backend/internal/job"
	"subidha360/backend/internal/notify"
	"subidha360/backend/internal/platform/filestore"
	"subidha360/backend/internal/platform/mongodb"
	"subidha360/backend/internal/user"
)

// Document kinds. A check needs both sides of the citizenship card and a
// selfie holding the card, so an admin can match the face to the card.
// Certificates and a police clearance report are optional extras.
const (
	DocCitizenshipFront = "citizenship_front"
	DocCitizenshipBack  = "citizenship_back"
	DocSelfie           = "selfie_with_card"
	DocCertificate      = "certificate"
	DocPoliceClearance  = "police_clearance"
	// DocSelfieCheck is the fresh selfie a verified provider sends when asked.
	DocSelfieCheck = "selfie_check"
)

// requiredDocs must all be present before a check can be sent.
var requiredDocs = []string{DocCitizenshipFront, DocCitizenshipBack, DocSelfie}

// photoOnlyDocs must be photos, because admins compare them with the person.
var photoOnlyDocs = []string{DocCitizenshipFront, DocCitizenshipBack, DocSelfie, DocSelfieCheck}

// identityDocs are the documents behind an identity check. Changing one
// clears a finished check.
var identityDocs = []string{DocCitizenshipFront, DocCitizenshipBack, DocSelfie}

const (
	maxFileBytes      = 5 << 20
	maxCertificates   = 5
	maxGalleryPhotos  = 12
	maxCaptionLength  = 120
	maxDaysOff        = 60
	daysOffHorizon    = 365
	maxLabelLength    = 80
	nepalOffsetSecond = 5*3600 + 45*60
)

var (
	imageTypes    = []string{"image/jpeg", "image/png", "image/webp"}
	documentTypes = []string{"image/jpeg", "image/png", "image/webp", "application/pdf"}
	nepal         = time.FixedZone("NPT", nepalOffsetSecond)
)

// Document is an identity document or certificate. Data is never sent in
// lists; it has its own route.
type Document struct {
	ID     string `bson:"_id" json:"id"`
	UserID string `bson:"user_id" json:"-"`
	Kind   string `bson:"kind" json:"kind"`
	Label  string `bson:"label,omitempty" json:"label,omitempty"`
	Type   string `bson:"type" json:"type"`
	Size   int    `bson:"size" json:"size"`
	// Data is empty once the file is in the file store.
	Data      []byte    `bson:"data,omitempty" json:"-"`
	CreatedAt time.Time `bson:"created_at" json:"created_at"`
}

// GalleryPhoto is a public picture of a provider's past work.
type GalleryPhoto struct {
	ID      string `bson:"_id" json:"id"`
	UserID  string `bson:"user_id" json:"-"`
	Caption string `bson:"caption,omitempty" json:"caption,omitempty"`
	// Before is the photo this one is the "after" of, shown as a pair.
	Before    string    `bson:"before,omitempty" json:"before,omitempty"`
	Type      string    `bson:"type" json:"-"`
	Data      []byte    `bson:"data,omitempty" json:"-"`
	CreatedAt time.Time `bson:"created_at" json:"created_at"`
}

type Service struct {
	client *mongo.Client
	docs   *mongo.Collection
	photos *mongo.Collection
	users  *user.Repo
	notify *notify.Service
	// docFiles and photoFiles hold contents in a file store, when one is
	// set up.
	docFiles   filestore.Files
	photoFiles filestore.Files
	now        func() time.Time
	// jitter picks a random wait up to max, so selfie checks cannot be
	// predicted.
	jitter func(max time.Duration) time.Duration
}

func NewService(client *mongo.Client, db *mongo.Database, users *user.Repo, n *notify.Service) *Service {
	return &Service{
		client:     client,
		docs:       db.Collection(mongodb.ProviderDocuments),
		photos:     db.Collection(mongodb.ProviderPhotos),
		docFiles:   filestore.Files{Prefix: filestore.PrefixDocuments},
		photoFiles: filestore.Files{Prefix: filestore.PrefixGallery},
		users:      users,
		notify:     n,
		now:        func() time.Time { return time.Now().UTC() },
		jitter:     func(max time.Duration) time.Duration { return time.Duration(rand.Int64N(int64(max))) },
	}
}

// SetFileStore keeps new documents and gallery photos in store instead of
// the database.
func (s *Service) SetFileStore(store filestore.Store) {
	s.docFiles.Store = store
	s.photoFiles.Store = store
}

func (s *Service) providerFor(ctx context.Context, id string) (*user.User, error) {
	u, err := s.users.Get(ctx, id)
	if err != nil {
		return nil, err
	}
	if !u.HasProviderProfile {
		return nil, apperr.Conflict("no_provider_profile", "create a provider profile first")
	}
	return u, nil
}

func checkFile(data []byte, allowed []string) (string, error) {
	if len(data) == 0 {
		return "", apperr.BadRequest("empty_file", "the file is empty")
	}
	if len(data) > maxFileBytes {
		return "", apperr.BadRequest("file_too_large", "files must be 5 MB or smaller")
	}
	kind := http.DetectContentType(data)
	if !slices.Contains(allowed, kind) {
		return "", apperr.BadRequest("invalid_file", "use a JPEG, PNG or WebP photo, or a PDF")
	}
	return kind, nil
}

// AddDocument stores a document. A new side of the citizenship card replaces
// the old one, and changes the documents behind any finished check, so that
// check is cleared and must be submitted again.
func (s *Service) AddDocument(ctx context.Context, userID, kind, label string, data []byte) (*Document, error) {
	switch kind {
	case DocCitizenshipFront, DocCitizenshipBack, DocSelfie, DocCertificate, DocPoliceClearance:
	default:
		return nil, apperr.BadRequest("invalid_kind", "unknown document kind")
	}
	label = strings.TrimSpace(label)
	if utf8.RuneCountInString(label) > maxLabelLength {
		return nil, apperr.BadRequest("invalid_label", "keep the name under 80 characters")
	}
	allowed := documentTypes
	if slices.Contains(photoOnlyDocs, kind) {
		allowed = imageTypes
	}
	fileType, err := checkFile(data, allowed)
	if err != nil {
		return nil, err
	}
	d := &Document{ID: uuid.NewString(), UserID: userID, Kind: kind, Label: label, Type: fileType, Size: len(data), Data: data, CreatedAt: s.now()}
	if d.Data, err = s.docFiles.Keep(ctx, d.ID, fileType, data); err != nil {
		return nil, err
	}
	err = mongodb.Tx(ctx, s.client, func(ctx context.Context) error {
		u, err := s.providerFor(ctx, userID)
		if err != nil {
			return err
		}
		if kind == DocPoliceClearance {
			// A police report has its own check, and a renewal must not
			// touch the identity badge.
			if _, err := s.docs.DeleteMany(ctx, bson.M{"user_id": userID, "kind": kind}); err != nil {
				return fmt.Errorf("replace document: %w", err)
			}
			if _, err := s.docs.InsertOne(ctx, d); err != nil {
				return fmt.Errorf("insert document: %w", err)
			}
			return s.users.SubmitPolice(ctx, userID, d.CreatedAt)
		}
		if u.Verification != nil && u.Verification.Status == user.CheckPending {
			return apperr.Conflict("check_in_progress", "wait for the current check to finish before changing documents")
		}
		if kind == DocCertificate {
			n, err := s.docs.CountDocuments(ctx, bson.M{"user_id": userID, "kind": DocCertificate})
			if err != nil {
				return fmt.Errorf("count certificates: %w", err)
			}
			if n >= maxCertificates {
				return apperr.Conflict("too_many_certificates", fmt.Sprintf("you can add up to %d certificates", maxCertificates))
			}
		} else {
			if _, err := s.docs.DeleteMany(ctx, bson.M{"user_id": userID, "kind": kind}); err != nil {
				return fmt.Errorf("replace document: %w", err)
			}
			if err := s.users.ResetCheck(ctx, userID); err != nil {
				return err
			}
		}
		if _, err := s.docs.InsertOne(ctx, d); err != nil {
			return fmt.Errorf("insert document: %w", err)
		}
		return nil
	})
	if err != nil {
		s.docFiles.Drop(ctx, d.ID)
		return nil, err
	}
	return d, nil
}

// Documents lists a provider's documents without their contents.
func (s *Service) Documents(ctx context.Context, userID string) ([]Document, error) {
	cur, err := s.docs.Find(ctx, bson.M{"user_id": userID},
		options.Find().SetSort(bson.D{{Key: "created_at", Value: 1}}).SetProjection(bson.M{"data": 0}))
	if err != nil {
		return nil, fmt.Errorf("find documents: %w", err)
	}
	rows := []Document{}
	if err := cur.All(ctx, &rows); err != nil {
		return nil, fmt.Errorf("read documents: %w", err)
	}
	return rows, nil
}

// Document returns one document with its contents. ownerID limits it to that
// owner's documents; admins pass "".
func (s *Service) Document(ctx context.Context, ownerID, id string) (*Document, error) {
	filter := bson.M{"_id": id}
	if ownerID != "" {
		filter["user_id"] = ownerID
	}
	var d Document
	err := s.docs.FindOne(ctx, filter).Decode(&d)
	if errors.Is(err, mongo.ErrNoDocuments) {
		return nil, apperr.NotFound("document_not_found", "document not found")
	}
	if err != nil {
		return nil, fmt.Errorf("load document: %w", err)
	}
	if d.Data, err = s.docFiles.Load(ctx, d.ID, d.Data); errors.Is(err, filestore.ErrNotFound) {
		return nil, apperr.NotFound("document_not_found", "document not found")
	} else if err != nil {
		return nil, fmt.Errorf("load document: %w", err)
	}
	return &d, nil
}

// DeleteDocument removes a document the provider no longer wants kept.
func (s *Service) DeleteDocument(ctx context.Context, userID, id string) error {
	return mongodb.Tx(ctx, s.client, func(ctx context.Context) error {
		u, err := s.users.Get(ctx, userID)
		if err != nil {
			return err
		}
		var d Document
		err = s.docs.FindOne(ctx, bson.M{"_id": id, "user_id": userID}, options.FindOne().SetProjection(bson.M{"data": 0})).Decode(&d)
		if errors.Is(err, mongo.ErrNoDocuments) {
			return apperr.NotFound("document_not_found", "document not found")
		}
		if err != nil {
			return fmt.Errorf("find document: %w", err)
		}
		if d.Kind == DocSelfieCheck {
			return apperr.Conflict("document_locked", "selfies sent for a check are kept for our team")
		}
		identity := slices.Contains(identityDocs, d.Kind)
		if identity && u.Verification != nil && u.Verification.Status == user.CheckPending {
			return apperr.Conflict("check_in_progress", "wait for the current check to finish before changing documents")
		}
		if _, err := s.docs.DeleteOne(ctx, bson.M{"_id": id}); err != nil {
			return fmt.Errorf("delete document: %w", err)
		}
		switch {
		case identity:
			return s.users.ResetCheck(ctx, userID)
		case d.Kind == DocPoliceClearance:
			return s.users.ClearPolice(ctx, userID)
		}
		return nil
	})
}

// SubmitCheck sends a provider's documents and card details to admins. Both
// sides of the citizenship card and a selfie with the card are required. A
// card number already approved on another account is refused.
func (s *Service) SubmitCheck(ctx context.Context, userID string, in IdentityInput) error {
	identity, err := in.clean(s.now())
	if err != nil {
		return err
	}
	return mongodb.Tx(ctx, s.client, func(ctx context.Context) error {
		if _, err := s.providerFor(ctx, userID); err != nil {
			return err
		}
		for _, kind := range requiredDocs {
			n, err := s.docs.CountDocuments(ctx, bson.M{"user_id": userID, "kind": kind})
			if err != nil {
				return fmt.Errorf("count documents: %w", err)
			}
			if n == 0 {
				return apperr.BadRequest("documents_missing", "add both sides of your citizenship card and a selfie holding it first")
			}
		}
		matches, err := s.users.IdentityMatches(ctx, identity.NumberKey, userID)
		if err != nil {
			return err
		}
		for _, m := range matches {
			if m.CheckStatus == user.CheckApproved {
				return apperr.Conflict("citizenship_in_use", "this citizenship number is already verified on another account. Contact support if this is your card")
			}
		}
		return s.users.SubmitCheck(ctx, userID, s.now(), identity)
	})
}

// AddPhoto adds a picture to a provider's public gallery. With before set it
// is the "after" photo of that earlier one, and the two show as a pair.
func (s *Service) AddPhoto(ctx context.Context, userID, caption, before string, data []byte) (*GalleryPhoto, error) {
	caption = strings.TrimSpace(caption)
	if utf8.RuneCountInString(caption) > maxCaptionLength {
		return nil, apperr.BadRequest("invalid_caption", "keep the caption under 120 characters")
	}
	kind, err := checkFile(data, imageTypes)
	if err != nil {
		return nil, err
	}
	p := &GalleryPhoto{ID: uuid.NewString(), UserID: userID, Caption: caption, Before: before, Type: kind, Data: data, CreatedAt: s.now()}
	if p.Data, err = s.photoFiles.Keep(ctx, p.ID, kind, data); err != nil {
		return nil, err
	}
	err = mongodb.Tx(ctx, s.client, func(ctx context.Context) error {
		if _, err := s.providerFor(ctx, userID); err != nil {
			return err
		}
		n, err := s.photos.CountDocuments(ctx, bson.M{"user_id": userID})
		if err != nil {
			return fmt.Errorf("count photos: %w", err)
		}
		if n >= maxGalleryPhotos {
			return apperr.Conflict("too_many_photos", fmt.Sprintf("your gallery can hold up to %d photos", maxGalleryPhotos))
		}
		if before != "" {
			if err := s.checkPair(ctx, userID, before); err != nil {
				return err
			}
		}
		if _, err := s.photos.InsertOne(ctx, p); err != nil {
			return fmt.Errorf("insert photo: %w", err)
		}
		return nil
	})
	if err != nil {
		s.photoFiles.Drop(ctx, p.ID)
		return nil, err
	}
	return p, nil
}

// Gallery lists a provider's photos, newest first, without their contents.
func (s *Service) Gallery(ctx context.Context, userID string) ([]GalleryPhoto, error) {
	cur, err := s.photos.Find(ctx, bson.M{"user_id": userID},
		options.Find().SetSort(bson.D{{Key: "created_at", Value: -1}}).SetProjection(bson.M{"data": 0}))
	if err != nil {
		return nil, fmt.Errorf("find photos: %w", err)
	}
	rows := []GalleryPhoto{}
	if err := cur.All(ctx, &rows); err != nil {
		return nil, fmt.Errorf("read photos: %w", err)
	}
	return rows, nil
}

// Photo returns one gallery photo with its contents.
func (s *Service) Photo(ctx context.Context, providerID, id string) (*GalleryPhoto, error) {
	var p GalleryPhoto
	err := s.photos.FindOne(ctx, bson.M{"_id": id, "user_id": providerID}).Decode(&p)
	if errors.Is(err, mongo.ErrNoDocuments) {
		return nil, apperr.NotFound("photo_not_found", "photo not found")
	}
	if err != nil {
		return nil, fmt.Errorf("load photo: %w", err)
	}
	if p.Data, err = s.photoFiles.Load(ctx, p.ID, p.Data); errors.Is(err, filestore.ErrNotFound) {
		return nil, apperr.NotFound("photo_not_found", "photo not found")
	} else if err != nil {
		return nil, fmt.Errorf("load photo: %w", err)
	}
	return &p, nil
}

// DeletePhoto removes a gallery photo.
func (s *Service) DeletePhoto(ctx context.Context, userID, id string) error {
	res, err := s.photos.DeleteOne(ctx, bson.M{"_id": id, "user_id": userID})
	if err != nil {
		return fmt.Errorf("delete photo: %w", err)
	}
	if res.DeletedCount == 0 {
		return apperr.NotFound("photo_not_found", "photo not found")
	}
	// Its "after" photo, if any, goes back to being a single photo.
	if _, err := s.photos.UpdateMany(ctx, bson.M{"user_id": userID, "before": id}, bson.M{"$unset": bson.M{"before": ""}}); err != nil {
		return fmt.Errorf("unpair photo: %w", err)
	}
	return nil
}

// checkPair makes sure an "after" photo can be paired with this one: it is
// the provider's own, is not itself an "after", and has no partner yet.
func (s *Service) checkPair(ctx context.Context, userID, before string) error {
	var p GalleryPhoto
	err := s.photos.FindOne(ctx, bson.M{"_id": before, "user_id": userID}, options.FindOne().SetProjection(bson.M{"data": 0})).Decode(&p)
	if errors.Is(err, mongo.ErrNoDocuments) {
		return apperr.NotFound("photo_not_found", "the before photo was not found")
	}
	if err != nil {
		return fmt.Errorf("load before photo: %w", err)
	}
	if p.Before != "" {
		return apperr.BadRequest("invalid_pair", "an after photo cannot have its own after photo")
	}
	n, err := s.photos.CountDocuments(ctx, bson.M{"user_id": userID, "before": before})
	if err != nil {
		return fmt.Errorf("count pairs: %w", err)
	}
	if n > 0 {
		return apperr.Conflict("already_paired", "this photo already has an after photo")
	}
	return nil
}

// SetAvailability checks and saves a weekly schedule and days off. Past days
// off are dropped, so the list only holds what still matters.
func (s *Service) SetAvailability(ctx context.Context, userID string, a *user.Availability) (*user.Availability, error) {
	if a == nil {
		return nil, s.users.SetAvailability(ctx, userID, nil)
	}
	clean := &user.Availability{Weekly: map[string][]string{}, DaysOff: []string{}}
	total := 0
	for day, slots := range a.Weekly {
		if !slices.Contains(user.Weekdays, day) {
			return nil, apperr.BadRequest("invalid_day", "days must be sun, mon, tue, wed, thu, fri or sat")
		}
		kept := []string{}
		for _, slot := range job.Slots {
			if slices.Contains(slots, slot) {
				kept = append(kept, slot)
			}
		}
		if len(kept) != len(slots) {
			return nil, apperr.BadRequest("invalid_slot", "unknown time slot")
		}
		if len(kept) > 0 {
			clean.Weekly[day] = kept
			total += len(kept)
		}
	}
	if total == 0 {
		return nil, apperr.BadRequest("no_hours", "choose at least one time you can work")
	}
	today := s.now().In(nepal).Format("2006-01-02")
	last := s.now().In(nepal).AddDate(0, 0, daysOffHorizon).Format("2006-01-02")
	for _, d := range a.DaysOff {
		if _, err := time.Parse("2006-01-02", d); err != nil {
			return nil, apperr.BadRequest("invalid_date", "days off must look like 2026-11-20")
		}
		if d > last {
			return nil, apperr.BadRequest("invalid_date", "days off can be up to a year ahead")
		}
		if d >= today && !slices.Contains(clean.DaysOff, d) {
			clean.DaysOff = append(clean.DaysOff, d)
		}
	}
	if len(clean.DaysOff) > maxDaysOff {
		return nil, apperr.BadRequest("too_many_days_off", fmt.Sprintf("you can mark up to %d days off", maxDaysOff))
	}
	slices.Sort(clean.DaysOff)
	if err := s.users.SetAvailability(ctx, userID, clean); err != nil {
		return nil, err
	}
	return clean, nil
}
