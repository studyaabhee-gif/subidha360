package app_test

import (
	"maps"
	"testing"
	"time"
)

func TestIdentityChecksQueueOldestFirst(t *testing.T) {
	h := newHarness(t)
	admin := h.admin()
	first := h.unverifiedProvider(ktmLat, ktmLng, 2000, plumbing)
	second := h.unverifiedProvider(ktmLat, ktmLng, 2000, plumbing)

	details := func(number string) map[string]any {
		d := maps.Clone(identityDetails)
		d["citizenship_number"] = number
		return d
	}
	h.sendCheck(first, details("27-01-75-11111"))
	time.Sleep(20 * time.Millisecond)
	h.sendCheck(second, details("27-01-75-22222"))

	rows := h.must(200, "GET", "/v1/admin/users?filter=checks", admin.access, nil)["items"].([]any)
	if len(rows) != 2 {
		t.Fatalf("queue = %v", rows)
	}
	a, b := rows[0].(map[string]any), rows[1].(map[string]any)
	if a["id"] != first.id || b["id"] != second.id {
		t.Fatalf("queue order = %v then %v, want the first sender first", a["id"], b["id"])
	}
	if a["check_submitted_at"] == nil {
		t.Fatalf("waiting time missing: %v", a)
	}

	o := h.must(200, "GET", "/v1/admin/overview", admin.access, nil)["attention"].(map[string]any)
	if o["identity_checks"] != 2.0 || o["oldest_check_since"] != a["check_submitted_at"] {
		t.Fatalf("overview attention = %v", o)
	}
}
