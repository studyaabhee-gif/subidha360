package app_test

import (
	"bytes"
	"net/http"
	"strings"
	"testing"
)

// The start of an MP4 file: enough for format detection.
var mp4Bytes = append([]byte("\x00\x00\x00\x18ftypmp42"), make([]byte, 2048)...)

func TestJobVideos(t *testing.T) {
	h := newHarness(t)
	seeker := h.login()
	offered := h.provider(ktmLat, ktmLng, 5000, 1)
	stranger := h.login()
	jobID := h.createJob(seeker, ktmLat, ktmLng, 1)
	videos := "/v1/jobs/" + jobID + "/videos"

	if status, _, _ := h.raw("POST", videos, seeker.access, pngBytes); status != 400 {
		t.Fatalf("non-video upload = %d", status)
	}
	if status, _, _ := h.raw("POST", videos, seeker.access, make([]byte, 30<<20+1)); status != 413 {
		t.Fatalf("oversized upload = %d", status)
	}
	if status, _, _ := h.raw("POST", videos, offered.access, mp4Bytes); status != 404 {
		t.Fatalf("provider upload = %d", status)
	}
	for i := range 2 {
		if status, body, _ := h.raw("POST", videos, seeker.access, mp4Bytes); status != 201 {
			t.Fatalf("upload %d = %d: %s", i, status, body)
		}
	}
	if status, _, _ := h.raw("POST", videos, seeker.access, mp4Bytes); status != 409 {
		t.Fatalf("third upload = %d", status)
	}
	first := h.must(200, "GET", "/v1/jobs/"+jobID, seeker.access, nil)["video_ids"].([]any)[0].(string)

	// A provider offered the job gets a link that plays without a login, and
	// seeks with range requests.
	link := h.must(200, "GET", videos+"/"+first+"/link", offered.access, nil)["url"].(string)
	status, body, headers := h.raw("GET", link, "", nil)
	if status != 200 || !bytes.Equal(body, mp4Bytes) {
		t.Fatalf("play = %d", status)
	}
	if headers.Get("Content-Type") != "video/mp4" || headers.Get("X-Content-Type-Options") != "nosniff" {
		t.Fatalf("headers = %v", headers)
	}
	req, _ := http.NewRequest("GET", h.srv.URL+link, nil)
	req.Header.Set("Range", "bytes=0-11")
	res, err := http.DefaultClient.Do(req)
	if err != nil {
		t.Fatal(err)
	}
	res.Body.Close()
	if res.StatusCode != http.StatusPartialContent {
		t.Fatalf("range request = %d", res.StatusCode)
	}

	// A tampered link, or one for another clip, is refused.
	if status, _, _ := h.raw("GET", strings.Replace(link, "sig=", "sig=0", 1), "", nil); status != 403 {
		t.Fatalf("tampered link = %d", status)
	}
	if status, _, _ := h.raw("GET", strings.Replace(link, first, "other", 1), "", nil); status != 403 {
		t.Fatalf("link for another clip = %d", status)
	}
	if status, _, _ := h.raw("GET", videos+"/"+first+"/link", stranger.access, nil); status != 404 {
		t.Fatalf("stranger link = %d", status)
	}
	if status, _, _ := h.raw("GET", videos+"/"+first+"/link", "", nil); status != 401 {
		t.Fatalf("anonymous link = %d", status)
	}

	h.must(404, "DELETE", videos+"/"+first, offered.access, nil)
	h.must(204, "DELETE", videos+"/"+first, seeker.access, nil)
	h.must(404, "DELETE", videos+"/"+first, seeker.access, nil)
	// The deleted clip no longer plays, even from a link given earlier.
	if status, _, _ := h.raw("GET", link, "", nil); status != 404 {
		t.Fatalf("play after delete = %d", status)
	}
	if status, _, _ := h.raw("POST", videos, seeker.access, mp4Bytes); status != 201 {
		t.Fatalf("upload after delete = %d", status)
	}
}

func TestVideosFreezeOnceWorkStarts(t *testing.T) {
	h := newHarness(t)
	seeker, _, jobID := h.startedJob()
	if status, _, _ := h.raw("POST", "/v1/jobs/"+jobID+"/videos", seeker.access, mp4Bytes); status != 409 {
		t.Fatalf("upload during work = %d", status)
	}
}
