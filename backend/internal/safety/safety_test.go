package safety

import (
	"slices"
	"testing"
)

func TestScan(t *testing.T) {
	cases := []struct {
		body string
		want []string
	}{
		{"I will come at 10 tomorrow", nil},
		{"The part costs Rs 1200, I will add it to the bid", nil},
		{"Call me on 9841234567", []string{ReasonContactShared}},
		{"my number is +977 984-123-4567", []string{ReasonContactShared}},
		{"98 4123 4567 is my number", []string{ReasonContactShared}},
		{"Just pay me cash when I finish", []string{ReasonOffPlatform}},
		{"Message me on WhatsApp", []string{ReasonOffPlatform}},
		{"esewa ma pathaunus", []string{ReasonOffPlatform}},
		{"नगद दिनुहोस्", []string{ReasonOffPlatform}},
		{"Send to my eSewa 9801234567 directly, pay direct", []string{ReasonContactShared, ReasonOffPlatform}},
		// Words that only contain a keyword are not flagged.
		{"The cashew tree in the yard", nil},
	}
	for _, c := range cases {
		if got := Scan(c.body); !slices.Equal(got, c.want) {
			t.Errorf("Scan(%q) = %v, want %v", c.body, got, c.want)
		}
	}
}

func TestMaskContacts(t *testing.T) {
	cases := []struct {
		body, want string
		masked     bool
	}{
		{"Call 9841234567", "Call ••••••", true},
		{"+977-984-123-4567 any time", "•••••• any time", true},
		{"Office 01-4412345", "Office ••••••", true},
		{"ram.thapa@gmail.com", "••••••", true},
		{"The part costs Rs 1500 and I come at 10:30", "The part costs Rs 1500 and I come at 10:30", false},
		{"Gate code 4412", "Gate code 4412", false},
	}
	for _, c := range cases {
		got, masked := MaskContacts(c.body)
		if got != c.want || masked != c.masked {
			t.Errorf("MaskContacts(%q) = %q, %v; want %q, %v", c.body, got, masked, c.want, c.masked)
		}
	}
}
