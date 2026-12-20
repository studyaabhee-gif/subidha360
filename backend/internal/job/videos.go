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
	"subidha360/backend/internal/platform/filestore"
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
	if err := s.storeVideo(ctx, id, videoID, kind, data); err != nil {
		return "", err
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
		if delErr := s.removeVideo(context.WithoutCancel(ctx), videoID); delErr != nil {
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
	return s.removeVideo(ctx, videoID)
}

// storeVideo keeps a clip in the file store, or in GridFS when there is none.
func (s *Service) storeVideo(ctx context.Context, jobID, videoID, kind string, data []byte) error {
	if s.videoFiles.Store != nil {
		return s.videoFiles.Store.Put(ctx, s.videoFiles.Key(videoID), kind, data)
	}
	opts := options.GridFSUpload().SetMetadata(bson.M{"job_id": jobID, "type": kind})
	if err := s.videos.UploadFromStreamWithID(ctx, videoID, videoID, bytes.NewReader(data), opts); err != nil {
		return fmt.Errorf("store video: %w", err)
	}
	return nil
}

// removeVideo deletes a clip from wherever it is kept.
func (s *Service) removeVideo(ctx context.Context, videoID string) error {
	if s.videoFiles.Store != nil {
		if err := s.videoFiles.Store.Delete(ctx, s.videoFiles.Key(videoID)); err != nil {
			return err
		}
	}
	if err := s.videos.Delete(ctx, videoID); err != nil && !errors.Is(err, mongo.ErrFileNotFound) {
		return fmt.Errorf("delete video: %w", err)
	}
	return nil
}

// openVideo finds a clip in the file store, then in GridFS, where clips
// uploaded before the store was set up wait to be moved.
func (s *Service) openVideo(ctx context.Context, videoID string) (kind string, modified time.Time, data io.ReadSeeker, closer io.Closer, err error) {
	if s.videoFiles.Store != nil {
		o, err := s.videoFiles.Store.Open(ctx, s.videoFiles.Key(videoID))
		if err == nil {
			head := make([]byte, 12)
			n, _ := io.ReadFull(o, head)
			if _, err := o.Seek(0, io.SeekStart); err != nil {
				o.Close()
				return "", time.Time{}, nil, nil, fmt.Errorf("read video: %w", err)
			}
			return videoType(head[:n]), o.Info().Modified, o, o, nil
		}
		if !errors.Is(err, filestore.ErrNotFound) {
			return "", time.Time{}, nil, nil, fmt.Errorf("open video: %w", err)
		}
	}
	stream, err := s.videos.OpenDownloadStream(ctx, videoID)
	if errors.Is(err, mongo.ErrFileNotFound) {
		return "", time.Time{}, nil, nil, errVideoNotFound
	}
	if err != nil {
		return "", time.Time{}, nil, nil, fmt.Errorf("open video: %w", err)
	}
	defer stream.Close()
	// Clips are small enough to hold in memory, which makes seeking simple.
	all, err := io.ReadAll(stream)
	if err != nil {
		return "", time.Time{}, nil, nil, fmt.Errorf("read video: %w", err)
	}
	file := stream.GetFile()
	kind, _ = file.Metadata.Lookup("type").StringValueOK()
	return kind, file.UploadDate, bytes.NewReader(all), io.NopCloser(nil), nil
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
	kind, modified, data, closer, err := s.openVideo(r.Context(), videoID)
	if err != nil {
		httpx.Error(w, err)
		return
	}
	defer closer.Close()
	h := w.Header()
	h.Set("Content-Type", kind)
	h.Set("X-Content-Type-Options", "nosniff")
	h.Set("Cache-Control", "private, max-age=900")
	http.ServeContent(w, r, "", modified, data)
}
