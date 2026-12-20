package app_test

import (
	"context"
	"testing"

	"go.mongodb.org/mongo-driver/v2/bson"

	"subidha360/backend/internal/platform/mongodb"
)

const pokharaLat, pokharaLng = 28.2096, 83.9856

func TestDemandMap(t *testing.T) {
	h := newHarness(t)
	admin := h.admin()
	h.provider(ktmLat, ktmLng, 2000, plumbing)
	seeker := h.login()

	// Two requests in Kathmandu reach the provider there.
	h.createJob(seeker, ktmLat, ktmLng, plumbing)
	h.createJob(seeker, ktmLat, ktmLng, plumbing)
	// Three in Pokhara reach nobody, and one of them ran out of time.
	var lost string
	for range 3 {
		lost = h.must(201, "POST", "/v1/jobs", seeker.access, map[string]any{
			"category_id": plumbing, "description": "Pipe burst", "address": "Lakeside, Pokhara",
			"lat": pokharaLat, "lng": pokharaLng,
		})["id"].(string)
	}
	// An electrical request in Pokhara, to filter out.
	h.must(201, "POST", "/v1/jobs", seeker.access, map[string]any{
		"category_id": electrical, "description": "No power", "address": "Lakeside", "lat": pokharaLat, "lng": pokharaLng,
	})
	_, err := h.db.Collection(mongodb.Jobs).UpdateOne(context.Background(), bson.M{"_id": lost},
		bson.M{"$set": bson.M{"status": "MANUAL_FALLBACK"}})
	if err != nil {
		t.Fatal(err)
	}

	h.must(403, "GET", "/v1/admin/demand", seeker.access, nil)
	h.must(400, "GET", "/v1/admin/demand?days=0", admin.access, nil)
	h.must(400, "GET", "/v1/admin/demand?category=999", admin.access, nil)

	m := h.must(200, "GET", "/v1/admin/demand?days=30&category=7", admin.access, nil)
	if m["jobs"] != 5.0 || m["no_providers"] != 3.0 || m["unmatched"] != 1.0 {
		t.Fatalf("totals = %v", m)
	}
	cells := m["cells"].([]any)
	if len(cells) != 2 {
		t.Fatalf("cells = %v", cells)
	}
	// The worst gap comes first.
	pokhara := cells[0].(map[string]any)
	if pokhara["place"] != "Lakeside" || pokhara["jobs"] != 3.0 || pokhara["no_providers"] != 3.0 ||
		pokhara["providers"] != 0.0 || pokhara["top_category_id"] != 7.0 {
		t.Fatalf("pokhara = %v", pokhara)
	}
	if lat := pokhara["lat"].(float64); lat < pokharaLat-0.02 || lat > pokharaLat+0.02 {
		t.Fatalf("pokhara square at %v", lat)
	}
	ktm := cells[1].(map[string]any)
	if ktm["jobs"] != 2.0 || ktm["no_providers"] != 0.0 || ktm["providers"] != 1.0 || ktm["place"] != "Baneshwor" {
		t.Fatalf("kathmandu = %v", ktm)
	}

	// Every service together.
	all := h.must(200, "GET", "/v1/admin/demand", admin.access, nil)
	if all["jobs"] != 6.0 || all["days"] != 30.0 {
		t.Fatalf("all services = %v", all)
	}
}
