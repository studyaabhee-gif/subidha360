// Package chat lets a job's customer and a provider message each other: before
// a provider is chosen, to ask questions, and while the job is under way.
// A customer can also message a provider they saved, outside any job.
//
// Each conversation is one customer and one provider, either about one job or
// direct. Messages
// can be text, photos, voice notes, locations and call records. Phone numbers
// and email addresses are hidden, so both sides keep the protection of paying
// through the app. What was hidden, edited or deleted stays visible to admins
// deciding a dispute.
package chat

import (
	"context"
	"errors"
	"fmt"
	"log/slog"
	"math"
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
	"subidha360/backend/internal/realtime"
	"subidha360/backend/internal/safety"
	"subidha360/backend/internal/translate"
	"subidha360/backend/internal/user"
)

// Message kinds.
const (
	KindText     = "text"
	KindPhoto    = "photo"
	KindVoice    = "voice"
	KindLocation = "location"
	KindCall     = "call"
)

// Call outcomes, recorded by the caller's app when a call ends.
var callOutcomes = []string{"answered", "missed", "declined"}

// Why a conversation cannot take new messages.
const (
	ReasonFinished      = "finished"
	ReasonOtherProvider = "other_provider"
	ReasonBlockedByYou  = "blocked_by_you"
	ReasonUnavailable   = "unavailable"
	// ReasonNotSaved closes a direct chat once the customer stops saving the
	// provider.
	ReasonNotSaved = "not_saved"
)

const (
	maxBody     = 1000
	pageSize    = 50
	maxPage     = 100
	listLimit   = 100
	previewLen  = 80
	maxClientID = 64
	// EditWindow is how long the sender can change or delete a message.
	EditWindow    = 5 * time.Minute
	maxFileBytes  = 5 << 20
	maxVoiceMs    = 2 * 60 * 1000
	maxCallSecs   = 4 * 60 * 60
	maxUnusedHour = 30
	noteMessage   = "chat.message"
	noteCall      = "chat.call"
)

var (
	photoTypes = []string{"image/jpeg", "image/png", "image/webp"}
	// Voice notes as browsers sniff them. MP4 audio sniffs as video.
	voiceTypes = map[string]string{
		"audio/wave": "audio/wav", "audio/mpeg": "audio/mpeg", "application/ogg": "audio/ogg",
		"video/webm": "audio/webm", "video/mp4": "audio/mp4", "audio/aiff": "audio/aiff",
	}
)

// Attachment describes a photo or voice note.
type Attachment struct {
	ID         string `bson:"id" json:"id"`
	Type       string `bson:"type" json:"type"`
	Bytes      int    `bson:"bytes" json:"bytes"`
	DurationMs int    `bson:"duration_ms,omitempty" json:"duration_ms,omitempty"`
}

type Point struct {
	Lat float64 `bson:"lat" json:"lat"`
	Lng float64 `bson:"lng" json:"lng"`
}

// Call records a voice or video call made in the app.
type Call struct {
	DurationS int    `bson:"duration_s" json:"duration_s"`
	Outcome   string `bson:"outcome" json:"outcome"`
	// Video is true for a call that started as a video call.
	Video bool `bson:"video,omitempty" json:"video,omitempty"`
}

// Revision is an earlier state of an edited or deleted message.
type Revision struct {
	Action     string      `bson:"action" json:"action"`
	Body       string      `bson:"body,omitempty" json:"body,omitempty"`
	Attachment *Attachment `bson:"attachment,omitempty" json:"attachment,omitempty"`
	Location   *Point      `bson:"location,omitempty" json:"location,omitempty"`
	At         time.Time   `bson:"at" json:"at"`
}

// Quote is the message a reply answers, as it read when the reply was sent.
// Edits and deletions of the original update it.
type Quote struct {
	ID       string `bson:"id" json:"id"`
	SenderID string `bson:"sender_id" json:"sender_id"`
	Kind     string `bson:"kind" json:"kind"`
	// Text is the original's text, shortened, with contact details hidden.
	Text    string `bson:"text" json:"text"`
	Deleted bool   `bson:"deleted,omitempty" json:"deleted,omitempty"`
}

// Reactions people can put on a message.
var Reactions = []string{"👍", "❤️", "😂", "😮", "😢", "🙏"}

type Message struct {
	ID       string `bson:"_id" json:"id"`
	ConvID   string `bson:"conv_id" json:"conv_id"`
	JobID    string `bson:"job_id" json:"job_id"`
	SenderID string `bson:"sender_id" json:"sender_id"`
	Kind     string `bson:"kind" json:"kind"`
	// Body is what both people see, with contact details hidden.
	Body   string `bson:"body" json:"body"`
	Masked bool   `bson:"masked,omitempty" json:"masked,omitempty"`
	// Original is the text before hiding, for admins only.
	Original   string      `bson:"original,omitempty" json:"-"`
	Attachment *Attachment `bson:"attachment,omitempty" json:"attachment,omitempty"`
	Location   *Point      `bson:"location,omitempty" json:"location,omitempty"`
	Call       *Call       `bson:"call,omitempty" json:"call,omitempty"`
	// ReplyTo is the message this one answers.
	ReplyTo *Quote `bson:"reply_to,omitempty" json:"reply_to,omitempty"`
	// Reactions holds each person's reaction, by user ID.
	Reactions map[string]string `bson:"reactions,omitempty" json:"reactions,omitempty"`
	// ClientID lets an app retry a send without it arriving twice.
	ClientID     string            `bson:"client_id,omitempty" json:"client_id,omitempty"`
	History      []Revision        `bson:"history,omitempty" json:"-"`
	Translations map[string]string `bson:"translations,omitempty" json:"-"`
	EditedAt     *time.Time        `bson:"edited_at,omitempty" json:"edited_at,omitempty"`
	DeletedAt    *time.Time        `bson:"deleted_at,omitempty" json:"deleted_at,omitempty"`
	CreatedAt    time.Time         `bson:"created_at" json:"created_at"`
}

// Preview is the latest message, for chat lists.
type Preview struct {
	SenderID string    `bson:"sender_id" json:"sender_id"`
	Kind     string    `bson:"kind" json:"kind"`
	Text     string    `bson:"text" json:"text"`
	Deleted  bool      `bson:"deleted,omitempty" json:"deleted,omitempty"`
	At       time.Time `bson:"at" json:"at"`
}

type Conversation struct {
	ID string `bson:"_id"`
	// JobID is the job talked about. A direct chat stores directKey instead,
	// so the one-chat-per-job-and-provider index also gives one direct chat
	// per customer and provider.
	JobID         string               `bson:"job_id"`
	Direct        bool                 `bson:"direct,omitempty"`
	SeekerID      string               `bson:"seeker_id"`
	ProviderID    string               `bson:"provider_id"`
	LastMessage   *Preview             `bson:"last_message,omitempty"`
	LastMessageAt time.Time            `bson:"last_message_at"`
	Unread        map[string]int       `bson:"unread,omitempty"`
	ReadAt        map[string]time.Time `bson:"read_at,omitempty"`
	Muted         []string             `bson:"muted,omitempty"`
	CreatedAt     time.Time            `bson:"created_at"`
}

// directKey stands in for the job of a customer's direct chats.
func directKey(seekerID string) string { return "direct:" + seekerID }

// job is the job the conversation is about, or "" for a direct chat.
func (c *Conversation) job() string {
	if c.Direct {
		return ""
	}
	return c.JobID
}

func (c *Conversation) other(userID string) string {
	if userID == c.SeekerID {
		return c.ProviderID
	}
	return c.SeekerID
}

// Person is the other side of a conversation.
type Person struct {
	ID   string `json:"id"`
	Name string `json:"name"`
}

// View is a conversation as one of its two people sees it.
type View struct {
	ID    string `json:"id"`
	JobID string `json:"job_id,omitempty"`
	// Direct chats are between a customer and a provider they saved, not
	// about one job.
	Direct     bool       `json:"direct"`
	CategoryID int        `json:"category_id"`
	ServiceID  string     `json:"service_id,omitempty"`
	JobStatus  job.Status `json:"job_status"`
	// Role is the viewer's side: seeker or provider.
	Role         string     `json:"role"`
	Other        Person     `json:"other"`
	LastMessage  *Preview   `json:"last_message,omitempty"`
	Unread       int        `json:"unread"`
	OtherReadAt  *time.Time `json:"other_read_at,omitempty"`
	Muted        bool       `json:"muted"`
	CanSend      bool       `json:"can_send"`
	ClosedReason string     `json:"closed_reason,omitempty"`
	// Blocked is true when the viewer blocked the other person.
	Blocked bool `json:"blocked"`
	// OtherOnline is whether the other person has the app open now. Only a
	// single chat fills it in; the list leaves it false.
	OtherOnline bool `json:"other_online"`
}

type attachmentDoc struct {
	ID         string `bson:"_id"`
	ConvID     string `bson:"conv_id"`
	UploaderID string `bson:"uploader_id"`
	Type       string `bson:"type"`
	// Data is empty once the file is in the file store.
	Data       []byte    `bson:"data,omitempty"`
	Size       int       `bson:"size,omitempty"`
	DurationMs int       `bson:"duration_ms,omitempty"`
	Used       bool      `bson:"used"`
	CreatedAt  time.Time `bson:"created_at"`
}

// Publisher sends live events to apps.
type Publisher interface {
	Publish(ctx context.Context, ev realtime.Event, to ...string)
	IsViewing(ctx context.Context, userID, conv string) bool
	Online(ctx context.Context, userID string) bool
	// Watch sends watcher "presence" events about target for a while.
	Watch(ctx context.Context, watcher, target string)
}

// IceServer helps two phones connect for a call.
type IceServer struct {
	URLs       []string `json:"urls"`
	Username   string   `json:"username,omitempty"`
	Credential string   `json:"credential,omitempty"`
}

type Service struct {
	client      *mongo.Client
	convs       *mongo.Collection
	messages    *mongo.Collection
	attachments *mongo.Collection
	jobs        *job.Service
	users       *user.Repo
	notify      *notify.Service
	safety      *safety.Service
	live        Publisher
	translator  translate.Translator
	ice         []IceServer
	cache       *permCache
	files       filestore.Files
	now         func() time.Time
}

func NewService(client *mongo.Client, db *mongo.Database, jobs *job.Service, users *user.Repo, n *notify.Service,
	safe *safety.Service, live Publisher, tr translate.Translator, ice []IceServer) *Service {
	return &Service{
		client:      client,
		convs:       db.Collection(mongodb.Conversations),
		messages:    db.Collection(mongodb.Messages),
		attachments: db.Collection(mongodb.ChatAttachments),
		jobs:        jobs, users: users, notify: n, safety: safe, live: live, translator: tr, ice: ice,
		cache: newPermCache(),
		files: filestore.Files{Prefix: filestore.PrefixChat},
		now:   func() time.Time { return time.Now().UTC() },
	}
}

// SetFileStore keeps new photos and voice notes in store instead of the
// database.
func (s *Service) SetFileStore(store filestore.Store) { s.files.Store = store }

var errNotFound = apperr.NotFound("conversation_not_found", "conversation not found")

// load returns a conversation the user is part of.
func (s *Service) load(ctx context.Context, userID, id string) (*Conversation, error) {
	var c Conversation
	err := s.convs.FindOne(ctx, bson.M{"_id": id}).Decode(&c)
	if errors.Is(err, mongo.ErrNoDocuments) {
		return nil, errNotFound
	}
	if err != nil {
		return nil, fmt.Errorf("load conversation: %w", err)
	}
	if userID != c.SeekerID && userID != c.ProviderID {
		return nil, errNotFound
	}
	return &c, nil
}

// jobAllows reports whether a job lets this provider's conversation take
// messages, and if not, why.
func jobAllows(j *job.Job, providerID string) (bool, string) {
	if j.ProviderID != "" {
		if j.ProviderID != providerID {
			return false, ReasonOtherProvider
		}
		switch j.Status {
		case job.StatusAccepted, job.StatusInProgress, job.StatusDisputed:
			return true, ""
		}
		return false, ReasonFinished
	}
	// Before a provider is chosen, the customer and each provider offered
	// the job can ask each other questions.
	if slices.Contains(job.OpenStatuses, j.Status) && slices.Contains(j.EligibleProviderIDs, providerID) {
		return true, ""
	}
	return false, ReasonFinished
}

// jobFor loads the conversation's job. Direct chats have none.
func (s *Service) jobFor(ctx context.Context, c *Conversation) (*job.Job, error) {
	if c.Direct {
		return nil, nil
	}
	return s.jobs.Load(ctx, c.JobID)
}

// state works out whether viewer may send in c now. j is nil for a direct
// chat.
func (s *Service) state(ctx context.Context, c *Conversation, j *job.Job, viewer *user.User) (bool, string) {
	other := c.other(viewer.ID)
	if slices.Contains(viewer.BlockedIDs, other) {
		return false, ReasonBlockedByYou
	}
	if slices.Contains(viewer.BlockPeers, other) {
		return false, ReasonUnavailable
	}
	if j == nil {
		return s.directAllows(ctx, c, viewer)
	}
	return jobAllows(j, c.ProviderID)
}

// directAllows keeps a direct chat open while the customer still has the
// provider saved, so a customer can end it just by removing them.
func (s *Service) directAllows(ctx context.Context, c *Conversation, viewer *user.User) (bool, string) {
	seeker := viewer
	if viewer.ID != c.SeekerID {
		var err error
		if seeker, err = s.users.Get(ctx, c.SeekerID); err != nil {
			return false, ReasonUnavailable
		}
	}
	if slices.Contains(seeker.FavoriteProviderIDs, c.ProviderID) {
		return true, ""
	}
	if viewer.ID == c.SeekerID {
		return false, ReasonNotSaved
	}
	return false, ReasonUnavailable
}

func closedError(reason string) error {
	switch reason {
	case ReasonBlockedByYou:
		return apperr.Forbidden("blocked", "you blocked this person. Unblock them to send messages")
	case ReasonUnavailable:
		return apperr.Forbidden("unavailable", "this person is not accepting messages from you")
	case ReasonOtherProvider:
		return apperr.Conflict("chat_closed", "the customer chose another provider, so this chat is closed")
	case ReasonNotSaved:
		return apperr.Conflict("chat_closed", "save this provider again to message them")
	}
	return apperr.Conflict("chat_closed", "chat is only open while a job is active")
}

func (s *Service) view(ctx context.Context, c *Conversation, viewer *user.User, j *job.Job, names map[string]string) View {
	other := c.other(viewer.ID)
	v := View{
		ID: c.ID, JobID: c.job(), Direct: c.Direct,
		Role: "provider", Other: Person{ID: other, Name: names[other]}, LastMessage: c.LastMessage,
		Unread: c.Unread[viewer.ID], Muted: slices.Contains(c.Muted, viewer.ID),
		Blocked: slices.Contains(viewer.BlockedIDs, other),
	}
	if j != nil {
		v.CategoryID, v.ServiceID, v.JobStatus = j.CategoryID, j.ServiceID, j.Status
	}
	if viewer.ID == c.SeekerID {
		v.Role = "seeker"
	}
	if at, ok := c.ReadAt[other]; ok {
		v.OtherReadAt = &at
	}
	v.CanSend, v.ClosedReason = s.state(ctx, c, j, viewer)
	return v
}

// View returns one conversation for its viewer.
func (s *Service) View(ctx context.Context, userID, id string) (*View, error) {
	c, err := s.load(ctx, userID, id)
	if err != nil {
		return nil, err
	}
	return s.viewOf(ctx, c, userID)
}

func (s *Service) viewOf(ctx context.Context, c *Conversation, userID string) (*View, error) {
	viewer, err := s.users.Get(ctx, userID)
	if err != nil {
		return nil, err
	}
	j, err := s.jobFor(ctx, c)
	if err != nil {
		return nil, err
	}
	names, err := s.users.Names(ctx, []string{c.other(userID)})
	if err != nil {
		return nil, err
	}
	v := s.view(ctx, c, viewer, j, names)
	// Someone who blocked or was blocked never sees the other come online.
	if !slices.Contains(viewer.BlockPeers, v.Other.ID) {
		v.OtherOnline = s.live.Online(ctx, v.Other.ID)
	}
	return &v, nil
}

// Start returns the conversation between a job's customer and a provider,
// creating it when the job allows them to talk. A customer names the
// provider; a provider always talks for themselves. Without a name the
// customer gets their assigned provider.
func (s *Service) Start(ctx context.Context, userID, jobID, providerID string) (*View, error) {
	j, err := s.jobs.Load(ctx, jobID)
	if err != nil {
		return nil, err
	}
	switch {
	case userID == j.SeekerID:
		if providerID == "" {
			providerID = j.ProviderID
		}
		if providerID == "" {
			return nil, apperr.BadRequest("provider_required", "choose which provider to message")
		}
	case userID == j.ProviderID || slices.Contains(j.EligibleProviderIDs, userID):
		providerID = userID
	default:
		// A provider whose chat closed when someone else was chosen can
		// still read it.
		providerID = userID
	}

	var c Conversation
	err = s.convs.FindOne(ctx, bson.M{"job_id": jobID, "provider_id": providerID}).Decode(&c)
	if err == nil {
		if userID != c.SeekerID && userID != c.ProviderID {
			return nil, errNotFound
		}
		return s.viewOf(ctx, &c, userID)
	}
	if !errors.Is(err, mongo.ErrNoDocuments) {
		return nil, fmt.Errorf("find conversation: %w", err)
	}
	// Without an earlier chat, only the customer, the assigned provider and
	// providers offered the job can start one.
	involved := userID == j.SeekerID || userID == j.ProviderID || slices.Contains(j.EligibleProviderIDs, userID)
	if !involved || (userID != j.SeekerID && userID != providerID) {
		return nil, errNotFound
	}
	if ok, reason := jobAllows(j, providerID); !ok {
		return nil, closedError(reason)
	}
	viewer, err := s.users.Get(ctx, userID)
	if err != nil {
		return nil, err
	}
	other := providerID
	if userID == providerID {
		other = j.SeekerID
	}
	if slices.Contains(viewer.BlockPeers, other) {
		if slices.Contains(viewer.BlockedIDs, other) {
			return nil, closedError(ReasonBlockedByYou)
		}
		return nil, closedError(ReasonUnavailable)
	}
	now := s.now()
	_, err = s.convs.UpdateOne(ctx, bson.M{"job_id": jobID, "provider_id": providerID}, bson.M{
		"$setOnInsert": bson.M{
			"_id": uuid.NewString(), "seeker_id": j.SeekerID, "last_message_at": time.Time{}, "created_at": now,
		},
	}, options.UpdateOne().SetUpsert(true))
	if err != nil && !mongo.IsDuplicateKeyError(err) {
		return nil, fmt.Errorf("start conversation: %w", err)
	}
	if err := s.convs.FindOne(ctx, bson.M{"job_id": jobID, "provider_id": providerID}).Decode(&c); err != nil {
		return nil, fmt.Errorf("load conversation: %w", err)
	}
	return s.viewOf(ctx, &c, userID)
}

// StartDirect returns a customer's direct chat with a provider they saved,
// creating it on first use. Only the customer can start one, so providers
// cannot message people who never asked.
func (s *Service) StartDirect(ctx context.Context, seekerID, providerID string) (*View, error) {
	seeker, err := s.users.Get(ctx, seekerID)
	if err != nil {
		return nil, err
	}
	if !slices.Contains(seeker.FavoriteProviderIDs, providerID) {
		return nil, apperr.Forbidden("not_saved", "save this provider first to message them directly")
	}
	if slices.Contains(seeker.BlockedIDs, providerID) {
		return nil, closedError(ReasonBlockedByYou)
	}
	if slices.Contains(seeker.BlockPeers, providerID) {
		return nil, closedError(ReasonUnavailable)
	}
	key := bson.M{"job_id": directKey(seekerID), "provider_id": providerID}
	_, err = s.convs.UpdateOne(ctx, key, bson.M{
		"$setOnInsert": bson.M{
			"_id": uuid.NewString(), "seeker_id": seekerID, "direct": true,
			"last_message_at": time.Time{}, "created_at": s.now(),
		},
	}, options.UpdateOne().SetUpsert(true))
	if err != nil && !mongo.IsDuplicateKeyError(err) {
		return nil, fmt.Errorf("start direct chat: %w", err)
	}
	var c Conversation
	if err := s.convs.FindOne(ctx, key).Decode(&c); err != nil {
		return nil, fmt.Errorf("load conversation: %w", err)
	}
	return s.viewOf(ctx, &c, seekerID)
}

// List returns the user's conversations that have messages, latest first.
func (s *Service) List(ctx context.Context, userID string) ([]View, error) {
	cur, err := s.convs.Find(ctx, bson.M{
		"$or":          bson.A{bson.M{"seeker_id": userID}, bson.M{"provider_id": userID}},
		"last_message": bson.M{"$exists": true},
	}, options.Find().SetSort(bson.D{{Key: "last_message_at", Value: -1}}).SetLimit(listLimit))
	if err != nil {
		return nil, fmt.Errorf("find conversations: %w", err)
	}
	var convs []Conversation
	if err := cur.All(ctx, &convs); err != nil {
		return nil, fmt.Errorf("read conversations: %w", err)
	}
	views := []View{}
	if len(convs) == 0 {
		return views, nil
	}
	viewer, err := s.users.Get(ctx, userID)
	if err != nil {
		return nil, err
	}
	jobIDs, others := make([]string, 0, len(convs)), make([]string, 0, len(convs))
	for i := range convs {
		if !convs[i].Direct {
			jobIDs = append(jobIDs, convs[i].JobID)
		}
		others = append(others, convs[i].other(userID))
	}
	jobs, err := s.jobs.LoadMany(ctx, jobIDs)
	if err != nil {
		return nil, err
	}
	names, err := s.users.Names(ctx, others)
	if err != nil {
		return nil, err
	}
	for i := range convs {
		j := jobs[convs[i].JobID]
		if j == nil && !convs[i].Direct {
			continue
		}
		views = append(views, s.view(ctx, &convs[i], viewer, j, names))
	}
	return views, nil
}

// Unread counts unread messages, in total and per job. Direct chats count
// only in the total.
func (s *Service) Unread(ctx context.Context, userID string) (int, map[string]int, error) {
	cur, err := s.convs.Find(ctx, bson.M{
		"$or":              bson.A{bson.M{"seeker_id": userID}, bson.M{"provider_id": userID}},
		"unread." + userID: bson.M{"$gt": 0},
	}, options.Find().SetProjection(bson.M{"job_id": 1, "direct": 1, "unread." + userID: 1}))
	if err != nil {
		return 0, nil, fmt.Errorf("find unread: %w", err)
	}
	var rows []Conversation
	if err := cur.All(ctx, &rows); err != nil {
		return 0, nil, fmt.Errorf("read unread: %w", err)
	}
	total, byJob := 0, map[string]int{}
	for _, c := range rows {
		n := c.Unread[userID]
		total += n
		if !c.Direct {
			byJob[c.JobID] += n
		}
	}
	return total, byJob, nil
}

// SendInput is a new message. Kind defaults to text.
type SendInput struct {
	Kind         string `json:"kind"`
	Body         string `json:"body"`
	AttachmentID string `json:"attachment_id"`
	Location     *Point `json:"location"`
	Call         *Call  `json:"call"`
	ClientID     string `json:"client_id"`
	// ReplyTo is the ID of an earlier message in the chat this one answers.
	ReplyTo string `json:"reply_to"`
}

func (in *SendInput) validate() error {
	in.Body = strings.TrimSpace(in.Body)
	if in.Kind == "" {
		in.Kind = KindText
	}
	if utf8.RuneCountInString(in.Body) > maxBody {
		return apperr.BadRequest("invalid_message", "messages can be up to 1000 characters")
	}
	if len(in.ClientID) > maxClientID {
		return apperr.BadRequest("invalid_client_id", "client_id is too long")
	}
	if len(in.ReplyTo) > 64 {
		return apperr.BadRequest("invalid_reply", "that message is not in this chat")
	}
	switch in.Kind {
	case KindText:
		if in.Body == "" {
			return apperr.BadRequest("invalid_message", "write a message first")
		}
	case KindPhoto, KindVoice:
		if in.AttachmentID == "" {
			return apperr.BadRequest("attachment_required", "upload the file first")
		}
		if in.Kind == KindVoice {
			in.Body = ""
		}
	case KindLocation:
		p := in.Location
		if p == nil || math.IsNaN(p.Lat) || math.IsNaN(p.Lng) || p.Lat < -90 || p.Lat > 90 || p.Lng < -180 || p.Lng > 180 {
			return apperr.BadRequest("invalid_location", "the location is not valid")
		}
		in.Body = ""
	case KindCall:
		if in.Call == nil || !slices.Contains(callOutcomes, in.Call.Outcome) ||
			in.Call.DurationS < 0 || in.Call.DurationS > maxCallSecs {
			return apperr.BadRequest("invalid_call", "the call record is not valid")
		}
		in.Body = ""
	default:
		return apperr.BadRequest("invalid_kind", "unknown kind of message")
	}
	return nil
}

func previewText(kind, body string) string {
	if utf8.RuneCountInString(body) > previewLen {
		body = string([]rune(body)[:previewLen-1]) + "…"
	}
	return body
}

// notificationText is how a message reads in a phone notification.
func notificationText(m *Message) string {
	switch m.Kind {
	case KindPhoto:
		if m.Body != "" {
			return "Photo: " + previewText(m.Kind, m.Body)
		}
		return "Sent a photo"
	case KindVoice:
		return "Sent a voice message"
	case KindLocation:
		return "Shared a location"
	case KindCall:
		if m.Call != nil && m.Call.Outcome != "answered" {
			return "Missed call"
		}
		return "Voice call"
	}
	return previewText(m.Kind, m.Body)
}

func groupKey(convID string) string { return "chat:" + convID }

// Send adds a message from one side of a conversation to the other.
func (s *Service) Send(ctx context.Context, senderID, convID string, in SendInput) (*Message, error) {
	if err := in.validate(); err != nil {
		return nil, err
	}
	c, err := s.load(ctx, senderID, convID)
	if err != nil {
		return nil, err
	}
	if in.ClientID != "" {
		var prior Message
		err := s.messages.FindOne(ctx, bson.M{"conv_id": convID, "sender_id": senderID, "client_id": in.ClientID}).Decode(&prior)
		if err == nil {
			return &prior, nil
		}
	}
	sender, err := s.users.Get(ctx, senderID)
	if err != nil {
		return nil, err
	}
	j, err := s.jobFor(ctx, c)
	if err != nil {
		return nil, err
	}
	if ok, reason := s.state(ctx, c, j, sender); !ok {
		return nil, closedError(reason)
	}

	now := s.now()
	m := &Message{
		ID: uuid.NewString(), ConvID: convID, JobID: c.job(), SenderID: senderID, Kind: in.Kind,
		Location: in.Location, Call: in.Call, ClientID: in.ClientID, CreatedAt: now,
	}
	m.Body, m.Masked = safety.MaskContacts(in.Body)
	if m.Masked {
		m.Original = in.Body
	}
	if in.ReplyTo != "" {
		if m.ReplyTo, err = s.quote(ctx, convID, in.ReplyTo); err != nil {
			return nil, err
		}
	}
	recipient := c.other(senderID)
	notifyRecipient := !slices.Contains(c.Muted, recipient) && !s.live.IsViewing(ctx, recipient, convID)

	err = mongodb.Tx(ctx, s.client, func(ctx context.Context) error {
		if in.AttachmentID != "" {
			a, err := s.claimAttachment(ctx, senderID, convID, in.AttachmentID, in.Kind)
			if err != nil {
				return err
			}
			m.Attachment = a
		}
		if _, err := s.messages.InsertOne(ctx, m); err != nil {
			return fmt.Errorf("insert message: %w", err)
		}
		_, err := s.convs.UpdateOne(ctx, bson.M{"_id": convID}, bson.M{
			"$set": bson.M{
				"last_message":        Preview{SenderID: senderID, Kind: m.Kind, Text: previewText(m.Kind, m.Body), At: now},
				"last_message_at":     now,
				"read_at." + senderID: now,
				"unread." + senderID:  0,
			},
			"$inc": bson.M{"unread." + recipient: 1},
		})
		if err != nil {
			return fmt.Errorf("update conversation: %w", err)
		}
		if !notifyRecipient {
			return nil
		}
		title := sender.DisplayName
		if title == "" {
			title = "New message"
		}
		latest := notificationText(m)
		return s.notify.EnqueueGrouped(ctx, notify.Message{
			UserID: recipient, JobID: c.job(), Type: noteMessage, Title: title, Body: latest,
			GroupKey: groupKey(convID),
		}, func(count int) string { return fmt.Sprintf("%d new messages. Latest: %s", count, latest) })
	})
	if mongo.IsDuplicateKeyError(err) && in.ClientID != "" {
		var prior Message
		if s.messages.FindOne(ctx, bson.M{"conv_id": convID, "sender_id": senderID, "client_id": in.ClientID}).Decode(&prior) == nil {
			return &prior, nil
		}
	}
	if err != nil {
		return nil, err
	}

	text := in.Body
	if text != "" {
		if err := s.safety.CheckMessage(ctx, senderID, c.job(), text); err != nil {
			// A failed check must not lose the message; it is only a warning sign.
			slog.Error("check message", "job", c.JobID, "err", err)
		}
	}
	s.live.Publish(ctx, realtime.Event{Type: "chat.message", Data: map[string]any{
		"conv_id": convID, "job_id": c.job(), "message": m,
	}}, c.SeekerID, c.ProviderID)
	return m, nil
}

// quote snapshots the message a reply answers.
func (s *Service) quote(ctx context.Context, convID, id string) (*Quote, error) {
	var m Message
	err := s.messages.FindOne(ctx, bson.M{"_id": id, "conv_id": convID}).Decode(&m)
	if errors.Is(err, mongo.ErrNoDocuments) {
		return nil, apperr.BadRequest("invalid_reply", "that message is not in this chat")
	}
	if err != nil {
		return nil, fmt.Errorf("load replied message: %w", err)
	}
	if m.DeletedAt != nil {
		return nil, apperr.Conflict("message_deleted", "that message was deleted")
	}
	return &Quote{ID: m.ID, SenderID: m.SenderID, Kind: m.Kind, Text: previewText(m.Kind, m.Body)}, nil
}

func (s *Service) claimAttachment(ctx context.Context, senderID, convID, id, kind string) (*Attachment, error) {
	var a attachmentDoc
	err := s.attachments.FindOneAndUpdate(ctx,
		bson.M{"_id": id, "conv_id": convID, "uploader_id": senderID, "used": false},
		bson.M{"$set": bson.M{"used": true}},
	).Decode(&a)
	if errors.Is(err, mongo.ErrNoDocuments) {
		return nil, apperr.BadRequest("invalid_attachment", "upload the file again")
	}
	if err != nil {
		return nil, fmt.Errorf("claim attachment: %w", err)
	}
	isPhoto := strings.HasPrefix(a.Type, "image/")
	if (kind == KindPhoto) != isPhoto {
		return nil, apperr.BadRequest("invalid_attachment", "that file does not match the kind of message")
	}
	return &Attachment{ID: a.ID, Type: a.Type, Bytes: max(a.Size, len(a.Data)), DurationMs: a.DurationMs}, nil
}

// Upload stores a photo or voice note for a message the user is about to
// send. kind is photo or voice; voice notes give their length.
func (s *Service) Upload(ctx context.Context, userID, convID, kind string, data []byte, durationMs int) (*Attachment, error) {
	c, err := s.load(ctx, userID, convID)
	if err != nil {
		return nil, err
	}
	sender, err := s.users.Get(ctx, userID)
	if err != nil {
		return nil, err
	}
	j, err := s.jobFor(ctx, c)
	if err != nil {
		return nil, err
	}
	if ok, reason := s.state(ctx, c, j, sender); !ok {
		return nil, closedError(reason)
	}
	sniffed := http.DetectContentType(data)
	var typ string
	switch kind {
	case KindPhoto:
		if !slices.Contains(photoTypes, sniffed) {
			return nil, apperr.BadRequest("invalid_photo", "photos must be JPEG, PNG or WebP images")
		}
		typ, durationMs = sniffed, 0
	case KindVoice:
		t, ok := voiceTypes[sniffed]
		if !ok {
			return nil, apperr.BadRequest("invalid_voice", "that recording could not be read")
		}
		if durationMs <= 0 || durationMs > maxVoiceMs+1000 {
			return nil, apperr.BadRequest("invalid_voice", "voice messages can be up to 2 minutes")
		}
		typ = t
	default:
		return nil, apperr.BadRequest("invalid_kind", "upload a photo or a voice message")
	}
	recent, err := s.attachments.CountDocuments(ctx, bson.M{
		"uploader_id": userID, "used": false, "created_at": bson.M{"$gte": s.now().Add(-time.Hour)},
	})
	if err != nil {
		return nil, fmt.Errorf("count uploads: %w", err)
	}
	if recent >= maxUnusedHour {
		return nil, apperr.TooManyRequests("too_many_uploads", "too many unsent files. Try again later")
	}
	a := attachmentDoc{
		ID: uuid.NewString(), ConvID: convID, UploaderID: userID, Type: typ, Size: len(data),
		DurationMs: durationMs, CreatedAt: s.now(),
	}
	if a.Data, err = s.files.Keep(ctx, a.ID, typ, data); err != nil {
		return nil, err
	}
	if _, err := s.attachments.InsertOne(ctx, a); err != nil {
		s.files.Drop(ctx, a.ID)
		return nil, fmt.Errorf("insert attachment: %w", err)
	}
	return &Attachment{ID: a.ID, Type: a.Type, Bytes: len(data), DurationMs: durationMs}, nil
}

// File returns an attachment's bytes to either side of its conversation.
func (s *Service) File(ctx context.Context, userID, convID, id string) (string, []byte, error) {
	if _, err := s.load(ctx, userID, convID); err != nil {
		return "", nil, err
	}
	return s.file(ctx, bson.M{"_id": id, "conv_id": convID})
}

// FileForAdmin returns any attachment on a job, for deciding disputes.
func (s *Service) FileForAdmin(ctx context.Context, jobID, id string) (string, []byte, error) {
	var c Conversation
	var a attachmentDoc
	if err := s.attachments.FindOne(ctx, bson.M{"_id": id}).Decode(&a); err != nil {
		return "", nil, apperr.NotFound("file_not_found", "file not found")
	}
	if err := s.convs.FindOne(ctx, bson.M{"_id": a.ConvID, "job_id": jobID}).Decode(&c); err != nil {
		return "", nil, apperr.NotFound("file_not_found", "file not found")
	}
	return s.contents(ctx, &a)
}

func (s *Service) file(ctx context.Context, filter bson.M) (string, []byte, error) {
	var a attachmentDoc
	err := s.attachments.FindOne(ctx, filter).Decode(&a)
	if errors.Is(err, mongo.ErrNoDocuments) {
		return "", nil, apperr.NotFound("file_not_found", "file not found")
	}
	if err != nil {
		return "", nil, fmt.Errorf("load attachment: %w", err)
	}
	return s.contents(ctx, &a)
}

func (s *Service) contents(ctx context.Context, a *attachmentDoc) (string, []byte, error) {
	data, err := s.files.Load(ctx, a.ID, a.Data)
	if errors.Is(err, filestore.ErrNotFound) {
		return "", nil, apperr.NotFound("file_not_found", "file not found")
	}
	if err != nil {
		return "", nil, fmt.Errorf("load attachment: %w", err)
	}
	return a.Type, data, nil
}

// Page is a run of messages, oldest first.
type Page struct {
	Conversation *View     `json:"conversation"`
	Messages     []Message `json:"messages"`
	// HasMore means older messages exist before this page.
	HasMore bool `json:"has_more"`
}

// Messages returns the latest messages, or those before the message with ID
// before, for loading older ones while scrolling up.
func (s *Service) Messages(ctx context.Context, userID, convID, before string, limit int) (*Page, error) {
	c, err := s.load(ctx, userID, convID)
	if err != nil {
		return nil, err
	}
	if limit <= 0 {
		limit = pageSize
	}
	limit = min(limit, maxPage)
	filter := bson.M{"conv_id": convID}
	if before != "" {
		var anchor Message
		if err := s.messages.FindOne(ctx, bson.M{"_id": before, "conv_id": convID}).Decode(&anchor); err != nil {
			return nil, apperr.BadRequest("invalid_cursor", "that message is not in this conversation")
		}
		filter["$or"] = bson.A{
			bson.M{"created_at": bson.M{"$lt": anchor.CreatedAt}},
			bson.M{"created_at": anchor.CreatedAt, "_id": bson.M{"$lt": anchor.ID}},
		}
	}
	cur, err := s.messages.Find(ctx, filter, options.Find().
		SetSort(bson.D{{Key: "created_at", Value: -1}, {Key: "_id", Value: -1}}).SetLimit(int64(limit+1)))
	if err != nil {
		return nil, fmt.Errorf("find messages: %w", err)
	}
	rows := []Message{}
	if err := cur.All(ctx, &rows); err != nil {
		return nil, fmt.Errorf("read messages: %w", err)
	}
	p := &Page{HasMore: len(rows) > limit}
	if p.HasMore {
		rows = rows[:limit]
	}
	slices.Reverse(rows)
	p.Messages = rows
	if p.Conversation, err = s.viewOf(ctx, c, userID); err != nil {
		return nil, err
	}
	return p, nil
}

// MarkRead records that the user has seen everything in a conversation. The
// other side's app shows it as a second tick.
func (s *Service) MarkRead(ctx context.Context, userID, convID string) error {
	c, err := s.load(ctx, userID, convID)
	if err != nil {
		return err
	}
	now := s.now()
	_, err = s.convs.UpdateOne(ctx, bson.M{"_id": convID}, bson.M{"$set": bson.M{
		"read_at." + userID: now, "unread." + userID: 0,
	}})
	if err != nil {
		return fmt.Errorf("mark read: %w", err)
	}
	if err := s.notify.MarkGroupRead(ctx, userID, groupKey(convID), now); err != nil {
		return err
	}
	s.live.Publish(ctx, realtime.Event{Type: "chat.read", Data: map[string]any{
		"conv_id": convID, "job_id": c.job(), "user_id": userID, "at": now,
	}}, c.SeekerID, c.ProviderID)
	return nil
}

// ownMessage loads a message its sender may still change.
func (s *Service) ownMessage(ctx context.Context, userID, convID, id string) (*Conversation, *Message, error) {
	c, err := s.load(ctx, userID, convID)
	if err != nil {
		return nil, nil, err
	}
	var m Message
	err = s.messages.FindOne(ctx, bson.M{"_id": id, "conv_id": convID}).Decode(&m)
	if errors.Is(err, mongo.ErrNoDocuments) {
		return nil, nil, apperr.NotFound("message_not_found", "message not found")
	}
	if err != nil {
		return nil, nil, fmt.Errorf("load message: %w", err)
	}
	if m.SenderID != userID {
		return nil, nil, apperr.Forbidden("not_your_message", "you can only change your own messages")
	}
	if m.DeletedAt != nil {
		return nil, nil, apperr.Conflict("message_deleted", "this message was deleted")
	}
	if s.now().Sub(m.CreatedAt) > EditWindow {
		return nil, nil, apperr.Conflict("edit_window_passed", "messages can only be changed for 5 minutes after sending")
	}
	return c, &m, nil
}

func (m *Message) visibleBody() string {
	if m.Original != "" {
		return m.Original
	}
	return m.Body
}

// Edit changes the text of a message sent in the last few minutes. Admins can
// still see what it said before.
func (s *Service) Edit(ctx context.Context, userID, convID, id, body string) (*Message, error) {
	body = strings.TrimSpace(body)
	if body == "" || utf8.RuneCountInString(body) > maxBody {
		return nil, apperr.BadRequest("invalid_message", "messages must be 1 to 1000 characters")
	}
	c, m, err := s.ownMessage(ctx, userID, convID, id)
	if err != nil {
		return nil, err
	}
	if m.Kind != KindText && m.Kind != KindPhoto {
		return nil, apperr.Conflict("not_editable", "only text can be edited")
	}
	now := s.now()
	masked, hid := safety.MaskContacts(body)
	set := bson.M{"body": masked, "masked": hid, "edited_at": now}
	unset := bson.M{}
	if hid {
		set["original"] = body
	} else {
		unset["original"] = ""
	}
	update := bson.M{"$set": set, "$push": bson.M{"history": Revision{Action: "edited", Body: m.visibleBody(), At: now}}}
	if len(unset) > 0 {
		update["$unset"] = unset
	}
	if _, err := s.messages.UpdateOne(ctx, bson.M{"_id": id}, update); err != nil {
		return nil, fmt.Errorf("edit message: %w", err)
	}
	if err := s.safety.CheckMessage(ctx, userID, c.job(), body); err != nil {
		slog.Error("check message", "job", c.JobID, "err", err)
	}
	if err := s.requote(ctx, convID, id, bson.M{"reply_to.text": previewText(m.Kind, masked)}); err != nil {
		return nil, err
	}
	return s.changed(ctx, c, id, previewText(m.Kind, masked), false)
}

// Delete removes a message sent in the last few minutes. Admins can still see
// what it said.
func (s *Service) Delete(ctx context.Context, userID, convID, id string) (*Message, error) {
	c, m, err := s.ownMessage(ctx, userID, convID, id)
	if err != nil {
		return nil, err
	}
	now := s.now()
	_, err = s.messages.UpdateOne(ctx, bson.M{"_id": id}, bson.M{
		"$set":   bson.M{"body": "", "masked": false, "deleted_at": now},
		"$unset": bson.M{"original": "", "attachment": "", "location": "", "translations": "", "reactions": ""},
		"$push": bson.M{"history": Revision{
			Action: "deleted", Body: m.visibleBody(), Attachment: m.Attachment, Location: m.Location, At: now,
		}},
	})
	if err != nil {
		return nil, fmt.Errorf("delete message: %w", err)
	}
	if err := s.requote(ctx, convID, id, bson.M{"reply_to.text": "", "reply_to.deleted": true}); err != nil {
		return nil, err
	}
	return s.changed(ctx, c, id, "", true)
}

// requote brings replies to a changed message up to date. The apps do the
// same for the messages they already hold when they hear of the change.
func (s *Service) requote(ctx context.Context, convID, id string, set bson.M) error {
	_, err := s.messages.UpdateMany(ctx, bson.M{"conv_id": convID, "reply_to.id": id}, bson.M{"$set": set})
	if err != nil {
		return fmt.Errorf("update replies: %w", err)
	}
	return nil
}

// React sets the user's reaction to a message, replacing any earlier one. An
// empty emoji takes it away. Reactions follow the same rules as sending, so
// a closed or blocked chat takes none. They never notify: a reaction is not
// worth buzzing a phone for.
func (s *Service) React(ctx context.Context, userID, convID, id, emoji string) (*Message, error) {
	if emoji != "" && !slices.Contains(Reactions, emoji) {
		return nil, apperr.BadRequest("invalid_reaction", "pick one of the offered reactions")
	}
	c, err := s.load(ctx, userID, convID)
	if err != nil {
		return nil, err
	}
	viewer, err := s.users.Get(ctx, userID)
	if err != nil {
		return nil, err
	}
	j, err := s.jobFor(ctx, c)
	if err != nil {
		return nil, err
	}
	if ok, reason := s.state(ctx, c, j, viewer); !ok {
		return nil, closedError(reason)
	}
	update := bson.M{"$unset": bson.M{"reactions." + userID: ""}}
	if emoji != "" {
		update = bson.M{"$set": bson.M{"reactions." + userID: emoji}}
	}
	var m Message
	err = s.messages.FindOneAndUpdate(ctx,
		bson.M{"_id": id, "conv_id": convID, "deleted_at": nil}, update,
		options.FindOneAndUpdate().SetReturnDocument(options.After)).Decode(&m)
	if errors.Is(err, mongo.ErrNoDocuments) {
		return nil, apperr.NotFound("message_not_found", "message not found")
	}
	if err != nil {
		return nil, fmt.Errorf("react: %w", err)
	}
	s.live.Publish(ctx, realtime.Event{Type: "chat.updated", Data: map[string]any{
		"conv_id": c.ID, "job_id": c.job(), "message": m,
	}}, c.SeekerID, c.ProviderID)
	return &m, nil
}

// changed refreshes the chat list preview if the changed message was the
// latest, and tells both apps.
func (s *Service) changed(ctx context.Context, c *Conversation, id, preview string, deleted bool) (*Message, error) {
	var m Message
	if err := s.messages.FindOne(ctx, bson.M{"_id": id}).Decode(&m); err != nil {
		return nil, fmt.Errorf("reload message: %w", err)
	}
	if c.LastMessage != nil && c.LastMessage.At.Equal(m.CreatedAt) && c.LastMessage.SenderID == m.SenderID {
		_, err := s.convs.UpdateOne(ctx, bson.M{"_id": c.ID}, bson.M{"$set": bson.M{
			"last_message.text": preview, "last_message.deleted": deleted,
		}})
		if err != nil {
			return nil, fmt.Errorf("update preview: %w", err)
		}
	}
	s.live.Publish(ctx, realtime.Event{Type: "chat.updated", Data: map[string]any{
		"conv_id": c.ID, "job_id": c.job(), "message": m,
	}}, c.SeekerID, c.ProviderID)
	return &m, nil
}

// Report flags a message someone received for the safety team.
func (s *Service) Report(ctx context.Context, userID, convID, id, reason, details string) (*safety.Flag, error) {
	c, err := s.load(ctx, userID, convID)
	if err != nil {
		return nil, err
	}
	var m Message
	if err := s.messages.FindOne(ctx, bson.M{"_id": id, "conv_id": convID}).Decode(&m); err != nil {
		return nil, apperr.NotFound("message_not_found", "message not found")
	}
	if m.SenderID == userID {
		return nil, apperr.BadRequest("own_message", "you cannot report your own message")
	}
	excerpt := m.visibleBody()
	if m.DeletedAt != nil && len(m.History) > 0 {
		excerpt = m.History[len(m.History)-1].Body
	}
	if m.Kind != KindText {
		excerpt = strings.TrimSpace("[" + m.Kind + "] " + excerpt)
	}
	return s.safety.ReportMessage(ctx, userID, m.SenderID, c.job(), id, reason, details, excerpt)
}

// SetBlocked blocks or unblocks the other person in a conversation. A block
// stops messages both ways and takes the customer's open jobs away from the
// provider.
func (s *Service) SetBlocked(ctx context.Context, userID, convID string, blocked bool) (*View, error) {
	c, err := s.load(ctx, userID, convID)
	if err != nil {
		return nil, err
	}
	other := c.other(userID)
	if blocked {
		if err := s.users.Block(ctx, userID, other); err != nil {
			return nil, err
		}
		if err := s.jobs.Separate(ctx, userID, other); err != nil {
			return nil, err
		}
	} else if err := s.users.Unblock(ctx, userID, other); err != nil {
		return nil, err
	}
	s.cache.forget(convID)
	s.live.Publish(ctx, realtime.Event{Type: "chat.changed", Data: map[string]any{
		"conv_id": convID, "job_id": c.job(),
	}}, c.SeekerID, c.ProviderID)
	return s.viewOf(ctx, c, userID)
}

// SetMuted turns notifications for one conversation off or on.
func (s *Service) SetMuted(ctx context.Context, userID, convID string, muted bool) (*View, error) {
	c, err := s.load(ctx, userID, convID)
	if err != nil {
		return nil, err
	}
	op := "$pull"
	if muted {
		op = "$addToSet"
	}
	if _, err := s.convs.UpdateOne(ctx, bson.M{"_id": convID}, bson.M{op: bson.M{"muted": userID}}); err != nil {
		return nil, fmt.Errorf("mute: %w", err)
	}
	if muted {
		c.Muted = append(c.Muted, userID)
	} else {
		c.Muted = slices.DeleteFunc(c.Muted, func(id string) bool { return id == userID })
	}
	return s.viewOf(ctx, c, userID)
}

// Translate returns a message's text in another language, remembering it so
// each message is only paid for once per language.
func (s *Service) Translate(ctx context.Context, userID, convID, id, to string) (string, error) {
	if !slices.Contains(translate.Languages, to) {
		return "", apperr.BadRequest("invalid_language", "choose English or Nepali")
	}
	if _, err := s.load(ctx, userID, convID); err != nil {
		return "", err
	}
	var m Message
	if err := s.messages.FindOne(ctx, bson.M{"_id": id, "conv_id": convID}).Decode(&m); err != nil {
		return "", apperr.NotFound("message_not_found", "message not found")
	}
	if m.Body == "" || m.DeletedAt != nil {
		return "", apperr.BadRequest("nothing_to_translate", "this message has no text")
	}
	if t, ok := m.Translations[to]; ok {
		return t, nil
	}
	if !s.translator.Enabled() {
		return "", translate.ErrUnavailable
	}
	text, err := s.translator.Translate(ctx, m.Body, to)
	if err != nil {
		var e *apperr.Error
		if errors.As(err, &e) {
			return "", err
		}
		slog.Error("translate", "err", err)
		return "", translate.ErrUnavailable
	}
	if _, err := s.messages.UpdateOne(ctx, bson.M{"_id": id}, bson.M{"$set": bson.M{"translations." + to: text}}); err != nil {
		slog.Warn("save translation", "err", err)
	}
	return text, nil
}

// Settings tells the app which optional features are on.
type Settings struct {
	Translation    bool        `json:"translation"`
	IceServers     []IceServer `json:"ice_servers"`
	EditWindowSecs int         `json:"edit_window_s"`
	MaxVoiceSecs   int         `json:"max_voice_s"`
	Reactions      []string    `json:"reactions"`
}

func (s *Service) Settings() Settings {
	return Settings{
		Translation: s.translator.Enabled(), IceServers: s.ice,
		EditWindowSecs: int(EditWindow / time.Second), MaxVoiceSecs: maxVoiceMs / 1000,
		Reactions: Reactions,
	}
}

// Migrate moves messages from before conversations existed into the
// conversation with each job's assigned provider. It does nothing once done.
func (s *Service) Migrate(ctx context.Context) error {
	var jobIDs []string
	res := s.messages.Distinct(ctx, "job_id", bson.M{"conv_id": bson.M{"$exists": false}})
	if err := res.Decode(&jobIDs); err != nil {
		return fmt.Errorf("find old messages: %w", err)
	}
	for _, jobID := range jobIDs {
		j, err := s.jobs.Load(ctx, jobID)
		if err != nil || j.ProviderID == "" {
			slog.Warn("old chat without a provider left as is", "job", jobID)
			continue
		}
		_, err = s.convs.UpdateOne(ctx, bson.M{"job_id": jobID, "provider_id": j.ProviderID}, bson.M{
			"$setOnInsert": bson.M{"_id": uuid.NewString(), "seeker_id": j.SeekerID, "created_at": j.CreatedAt},
		}, options.UpdateOne().SetUpsert(true))
		if err != nil {
			return fmt.Errorf("create conversation: %w", err)
		}
		var c Conversation
		if err := s.convs.FindOne(ctx, bson.M{"job_id": jobID, "provider_id": j.ProviderID}).Decode(&c); err != nil {
			return fmt.Errorf("load conversation: %w", err)
		}
		_, err = s.messages.UpdateMany(ctx, bson.M{"job_id": jobID, "conv_id": bson.M{"$exists": false}},
			bson.M{"$set": bson.M{"conv_id": c.ID, "kind": KindText}})
		if err != nil {
			return fmt.Errorf("move messages: %w", err)
		}
		var last Message
		err = s.messages.FindOne(ctx, bson.M{"conv_id": c.ID},
			options.FindOne().SetSort(bson.D{{Key: "created_at", Value: -1}})).Decode(&last)
		if err != nil {
			continue
		}
		_, err = s.convs.UpdateOne(ctx, bson.M{"_id": c.ID}, bson.M{"$set": bson.M{
			"last_message":            Preview{SenderID: last.SenderID, Kind: KindText, Text: previewText(KindText, last.Body), At: last.CreatedAt},
			"last_message_at":         last.CreatedAt,
			"read_at." + j.SeekerID:   last.CreatedAt,
			"read_at." + j.ProviderID: last.CreatedAt,
		}})
		if err != nil {
			return fmt.Errorf("update conversation: %w", err)
		}
	}
	return nil
}
