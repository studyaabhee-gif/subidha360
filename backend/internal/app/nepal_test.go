package app_test

import "testing"

func TestWorkMustBeInNepal(t *testing.T) {
	h := newHarness(t)
	seeker := h.login()

	h.must(400, "POST", "/v1/jobs", seeker.access, map[string]any{
		"category_id": 1, "description": "Leaking tap", "address": "London", "lat": 51.5, "lng": -0.12,
	})

	provider := h.login()
	h.must(400, "PUT", "/v1/me/provider-profile", provider.access, map[string]any{
		"category_ids": []int{1},
		"radius":       map[string]float64{"lat": 28.61, "lng": 77.21, "meters": 5000},
	})
	h.must(400, "PUT", "/v1/me/provider-profile", provider.access, map[string]any{
		"category_ids": []int{1},
		"polygon":      [][2]float64{{85.30, 27.70}, {77.21, 28.61}, {85.35, 27.74}},
	})
	h.must(200, "PUT", "/v1/me/provider-profile", provider.access, map[string]any{
		"category_ids": []int{1},
		"radius":       map[string]float64{"lat": 27.7172, "lng": 85.324, "meters": 5000},
	})
}
