// Package translate turns chat messages between Nepali and English, so a
// customer and a provider can understand each other whichever they write in.
package translate

import (
	"bytes"
	"context"
	"encoding/json"
	"fmt"
	"html"
	"io"
	"net/http"
	"slices"
	"time"

	"golang.org/x/oauth2/google"

	"subidha360/backend/internal/apperr"
)

// Languages a message can be translated into.
var Languages = []string{"en", "ne"}

// Translator turns text into another language.
type Translator interface {
	Enabled() bool
	Translate(ctx context.Context, text, to string) (string, error)
}

// ErrUnavailable is returned when translation is switched off or failing.
var ErrUnavailable = apperr.New(http.StatusServiceUnavailable, "translation_unavailable", "translation is not available right now")

// Off is used when no translation service is set up.
type Off struct{}

func (Off) Enabled() bool { return false }

func (Off) Translate(context.Context, string, string) (string, error) { return "", ErrUnavailable }

const (
	scope   = "https://www.googleapis.com/auth/cloud-translation"
	timeout = 10 * time.Second
	maxErr  = 2048
)

// Google uses the Cloud Translation API with a service account. The Firebase
// key works once the API is enabled on the same Google Cloud project, which
// needs billing switched on there.
type Google struct {
	url  string
	http *http.Client
}

// NewGoogle builds a client from a service account JSON key.
func NewGoogle(projectID string, serviceAccount []byte) (*Google, error) {
	conf, err := google.JWTConfigFromJSON(serviceAccount, scope)
	if err != nil {
		return nil, fmt.Errorf("read translation credentials: %w", err)
	}
	client := conf.Client(context.Background())
	client.Timeout = timeout
	return &Google{
		url:  "https://translation.googleapis.com/v3/projects/" + projectID + ":translateText",
		http: client,
	}, nil
}

func (*Google) Enabled() bool { return true }

// Translate detects the source language itself.
func (g *Google) Translate(ctx context.Context, text, to string) (string, error) {
	if !slices.Contains(Languages, to) {
		return "", apperr.BadRequest("invalid_language", "choose English or Nepali")
	}
	body, err := json.Marshal(map[string]any{
		"contents": []string{text}, "targetLanguageCode": to, "mimeType": "text/plain",
	})
	if err != nil {
		return "", fmt.Errorf("encode translation: %w", err)
	}
	req, err := http.NewRequestWithContext(ctx, http.MethodPost, g.url, bytes.NewReader(body))
	if err != nil {
		return "", fmt.Errorf("build translation request: %w", err)
	}
	req.Header.Set("Content-Type", "application/json")
	res, err := g.http.Do(req)
	if err != nil {
		return "", fmt.Errorf("translation request: %w", err)
	}
	defer res.Body.Close()
	if res.StatusCode != http.StatusOK {
		msg, _ := io.ReadAll(io.LimitReader(res.Body, maxErr))
		return "", fmt.Errorf("translation failed: %s: %s", res.Status, msg)
	}
	var out struct {
		Translations []struct {
			TranslatedText string `json:"translatedText"`
		} `json:"translations"`
	}
	if err := json.NewDecoder(res.Body).Decode(&out); err != nil {
		return "", fmt.Errorf("read translation: %w", err)
	}
	if len(out.Translations) == 0 {
		return "", fmt.Errorf("translation returned nothing")
	}
	return html.UnescapeString(out.Translations[0].TranslatedText), nil
}
