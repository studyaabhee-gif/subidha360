package job

import (
	"bytes"
	"context"
	"crypto/hmac"
	"crypto/sha256"
	"encoding/hex"
	"errors"
	"fmt"
	"io"
	"net/http"
	"net/url"
	"slices"
	"strconv"
	"time"

	"github.com/google/uuid"
	"go.mongodb.org/mongo-driver/v2/bson"
	"go.mongodb.org/mongo-driver/v2/mongo"
	"go.mongodb.org/mongo-driver/v2/mongo/options"

	"subidha360/backend/internal/apperr"
	"subidha360/backend/internal/auth"
	"subidha360/backend/internal/platform/httpx"
	"subidha360/backend/internal/platform/mongodb"
)

const (
	maxJobVideos = 2
	// maxVideoBytes fits about 30 seconds filmed at the app's camera setting.
	maxVideoBytes = 30 << 20
	// videoLinkTTL is how long a playback link works. Long enough to watch a
	// clip twice, short enough that a shared link soon stops working.
	videoLinkTTL = 15 * time.Minute
)

var errVideoNotFound = apperr.NotFound("video_not_found", "video not found")

// videoType names a clip's format from its first bytes. Phones record MP4
// (Android), QuickTime (iPhone) or WebM (browsers).
func videoType(data []byte) string {
	if len(data) >= 12 && string(data[4:8]) == "ftyp" {
		if string(data[8:10]) == "qt" {
			return "video/quicktime"
		}
		return "video/mp4"
	}
	if bytes.HasPrefix(data, []byte{0x1A, 0x45, 0xDF, 0xA3}) {
		return "video/webm"
	}
	return ""
}

// AddVideo stores a clip of the problem and returns its ID.
func (s *Service) AddVideo(ctx context.Context, seekerID, id string, data []byte) (string, error) {
	kind := videoType(data)
	if kind == "" {
		return "", apperr.BadRequest("invalid_video", "videos must be MP4, MOV or WebM files")
	}
	// Checking first saves storing a file that would be refused.
	if _, err := s.seekerJob(ctx, seekerID, id); err != nil {
		return "", err
	}
	videoID := uuid.NewString()
	// The file is too large for a transaction, so it is stored first and
	// removed again if the job refuses it.
	opts := options.GridFSUpload().SetMetadata(bson.M{"job_id": id, "type": kind})
	if err := s.videos.UploadFromStreamWithID(ctx, videoID, videoID, bytes.NewReader(data), opts); err != nil {
		return "", fmt.Errorf("store video: %w", err)
	}
	err := mongodb.Tx(ctx, s.client, func(ctx context.Context) error {
		if _, err := s.seekerJob(ctx, seekerID, id); err != nil {
			return err
		}
		// Matching on the last allowed slot keeps the limit true under
		// concurrent uploads.
		res, err := s.jobs.UpdateOne(ctx, bson.M{
			"_id": id, fmt.Sprintf("video_ids.%d", maxJobVideos-1): bson.M{"$exists": false},
		}, bson.M{"$push": bson.M{"video_ids": videoID}})
		if err != nil {
			return fmt.Errorf("add video id: %w", err)
		}
		if res.ModifiedCount == 0 {
			return apperr.Conflict("too_many_videos", fmt.Sprintf("a job can have up to %d videos", maxJobVideos))
		}
		return nil
	})
	if err != nil {
		if delErr := s.videos.Delete(context.WithoutCancel(ctx), videoID); delErr != nil {
			return "", errors.Join(err, fmt.Errorf("remove refused video: %w", delErr))
		}
		return "", err
	}
	return videoID, nil
}

// DeleteVideo removes a clip the seeker no longer wants shared.
func (s *Service) DeleteVideo(ctx context.Context, seekerID, id, videoID string) error {
	err := mongodb.Tx(ctx, s.client, func(ctx context.Context) error {
		if _, err := s.seekerJob(ctx, seekerID, id); err != nil {
			return err
		}
		res, err := s.jobs.UpdateOne(ctx, bson.M{"_id": id, "video_ids": videoID}, bson.M{"$pull": bson.M{"video_ids": videoID}})
		if err != nil {
			return fmt.Errorf("remove video id: %w", err)
		}
		if res.ModifiedCount == 0 {
			return errVideoNotFound
		}
		return nil
	})
	if err != nil {
		return err
	}
	if err := s.videos.Delete(ctx, videoID); err != nil && !errors.Is(err, mongo.ErrFileNotFound) {
		return fmt.Errorf("delete video: %w", err)
	}
	return nil
}

// VideoLink gives anyone who may see the job a short-lived link to play one
// of its clips.
func (s *Service) VideoLink(ctx context.Context, viewerID, id, videoID string, now time.Time) (string, error) {
	j, err := s.Get(ctx, viewerID, id)
	if err != nil {
		return "", err
	}
	if !slices.Contains(j.VideoIDs, videoID) {
		return "", errVideoNotFound
	}
	exp := strconv.FormatInt(now.Add(videoLinkTTL).Unix(), 10)
	q := url.Values{"exp": {exp}, "sig": {s.signVideo(videoID, exp)}}
	return "/v1/media/videos/" + url.PathEscape(videoID) + "?" + q.Encode(), nil
}

func (s *Service) signVideo(videoID, exp string) string {
	mac := hmac.New(sha256.New, []byte("job-video-link:"+s.opts.LinkSecret))
	mac.Write([]byte(videoID + "|" + exp))
	return hex.EncodeToString(mac.Sum(nil))
}

// checkVideoLink accepts a link this server signed that has not expired.
func (s *Service) checkVideoLink(videoID, exp, sig string, now time.Time) bool {
	until, err := strconv.ParseInt(exp, 10, 64)
	if err != nil || now.Unix() > until {
		return false
	}
	return hmac.Equal([]byte(sig), []byte(s.signVideo(videoID, exp)))
}

func (s *Service) handleAddVideo(w http.ResponseWriter, r *http.Request) {
	data, err := io.ReadAll(http.MaxBytesReader(w, r.Body, maxVideoBytes))
	if err != nil {
		var tooBig *http.MaxBytesError
		if errors.As(err, &tooBig) {
			httpx.Error(w, apperr.New(http.StatusRequestEntityTooLarge, "video_too_large", "videos can be up to 30 MB"))
			return
		}
		httpx.Error(w, apperr.BadRequest("invalid_video", "the video could not be read"))
		return
	}
	videoID, err := s.AddVideo(r.Context(), auth.UserID(r.Context()), r.PathValue("id"), data)
	if err != nil {
		httpx.Error(w, err)
		return
	}
	httpx.JSON(w, http.StatusCreated, map[string]string{"id": videoID})
}

func (s *Service) handleVideoLink(w http.ResponseWriter, r *http.Request) {
	link, err := s.VideoLink(r.Context(), auth.UserID(r.Context()), r.PathValue("id"), r.PathValue("videoID"), time.Now())
	if err != nil {
		httpx.Error(w, err)
		return
	}
	httpx.JSON(w, http.StatusOK, map[string]string{"url": link})
}

func (s *Service) handleDeleteVideo(w http.ResponseWriter, r *http.Request) {
	if err := s.DeleteVideo(r.Context(), auth.UserID(r.Context()), r.PathValue("id"), r.PathValue("videoID")); err != nil {
		httpx.Error(w, err)
		return
	}
	w.WriteHeader(http.StatusNoContent)
}

// handleStreamVideo plays a clip from a signed link. It answers range
// requests, which phone video players use to buffer and seek.
func (s *Service) handleStreamVideo(w http.ResponseWriter, r *http.Request) {
	videoID := r.PathValue("videoID")
	q := r.URL.Query()
	if !s.checkVideoLink(videoID, q.Get("exp"), q.Get("sig"), time.Now()) {
		httpx.Error(w, apperr.Forbidden("invalid_link", "this video link has expired; open the job again"))
		return
	}
	stream, err := s.videos.OpenDownloadStream(r.Context(), videoID)
	if errors.Is(err, mongo.ErrFileNotFound) {
		httpx.Error(w, errVideoNotFound)
		return
	}
	if err != nil {
		httpx.Error(w, fmt.Errorf("open video: %w", err))
		return
	}
	defer stream.Close()
	// Clips are small enough to hold in memory, which makes seeking simple.
	data, err := io.ReadAll(stream)
	if err != nil {
		httpx.Error(w, fmt.Errorf("read video: %w", err))
		return
	}
	file := stream.GetFile()
	kind, _ := file.Metadata.Lookup("type").StringValueOK()
	h := w.Header()
	h.Set("Content-Type", kind)
	h.Set("X-Content-Type-Options", "nosniff")
	h.Set("Cache-Control", "private, max-age=900")
	http.ServeContent(w, r, "", file.UploadDate, bytes.NewReader(data))
}
