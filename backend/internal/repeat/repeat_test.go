package repeat

import (
	"testing"
	"time"
)

func TestNextVisit(t *testing.T) {
	day := func(s string) time.Time {
		d, err := parseDay(s)
		if err != nil {
			t.Fatal(err)
		}
		return d
	}
	for _, tc := range []struct {
		every, from string
		anchor      int
		want        string
	}{
		{Weekly, "2026-12-28", 28, "2027-01-04"},
		{Fortnightly, "2026-12-28", 28, "2027-01-11"},
		{Monthly, "2026-12-15", 15, "2027-01-15"},
		// A plan on the 31st falls back to the last day of a short month,
		// then returns to the 31st.
		{Monthly, "2027-01-31", 31, "2027-02-28"},
		{Monthly, "2027-02-28", 31, "2027-03-31"},
		{Monthly, "2028-01-30", 30, "2028-02-29"},
	} {
		if got := next(tc.every, day(tc.from), tc.anchor).Format(time.DateOnly); got != tc.want {
			t.Errorf("%s after %s = %s, want %s", tc.every, tc.from, got, tc.want)
		}
	}
	// Posted two days before, at 9 in the morning in Nepal.
	if got := postAt(day("2027-01-10")); !got.Equal(time.Date(2027, 1, 8, 3, 15, 0, 0, time.UTC)) {
		t.Errorf("post at = %v", got)
	}
}
