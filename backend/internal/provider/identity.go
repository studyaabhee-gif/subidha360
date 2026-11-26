package provider

import (
	"strconv"
	"strings"
	"time"
	"unicode"
	"unicode/utf8"

	"subidha360/backend/internal/apperr"
	"subidha360/backend/internal/user"
)

// IdentityInput is what a provider types from their citizenship card.
type IdentityInput struct {
	FullName          string `json:"full_name"`
	CitizenshipNumber string `json:"citizenship_number"`
	// DateOfBirth is in Bikram Sambat, as printed on the card: YYYY-MM-DD.
	DateOfBirth string `json:"date_of_birth"`
	District    string `json:"district"`
}

// minAge is the youngest a provider may be. Nepal issues citizenship at 16,
// so a valid card alone does not prove this.
const minAge = 18

// maxAge bounds the birth year from below. It also catches a date typed in
// the Gregorian calendar by mistake: 1995 AD reads as a BS year 88 years ago.
const maxAge = 80

// clean checks the details and returns them ready to store.
func (in IdentityInput) clean(now time.Time) (*user.Identity, error) {
	name := strings.Join(strings.Fields(in.FullName), " ")
	if n := utf8.RuneCountInString(name); n < 3 || n > 80 {
		return nil, apperr.BadRequest("invalid_full_name", "enter your full name exactly as it is on your citizenship card")
	}
	number := strings.Join(strings.Fields(in.CitizenshipNumber), " ")
	key := NumberKey(number)
	if len(key) < 4 || len(key) > 24 || !strings.ContainsAny(key, "0123456789") || utf8.RuneCountInString(number) > 40 {
		return nil, apperr.BadRequest("invalid_citizenship_number", "enter the citizenship number exactly as it is on your card")
	}
	district := strings.Join(strings.Fields(in.District), " ")
	if n := utf8.RuneCountInString(district); n < 2 || n > 40 {
		return nil, apperr.BadRequest("invalid_district", "enter the district that issued your card")
	}
	dob, err := checkBirthDate(strings.TrimSpace(in.DateOfBirth), now)
	if err != nil {
		return nil, err
	}
	return &user.Identity{FullName: name, CitizenshipNumber: number, NumberKey: key, DateOfBirth: dob, District: district}, nil
}

// NumberKey reduces a card number to upper-case letters and ASCII digits, so
// "27-01-75-12345", "27/01/75/12345" and the same number in Devanagari
// digits all match.
func NumberKey(number string) string {
	var b strings.Builder
	for _, r := range number {
		switch {
		case r >= '०' && r <= '९':
			b.WriteRune('0' + (r - '०'))
		case r < unicode.MaxASCII && (unicode.IsDigit(r) || unicode.IsLetter(r)):
			b.WriteRune(unicode.ToUpper(r))
		}
	}
	return b.String()
}

// bsYear is the Bikram Sambat year on a date. The BS year starts in mid
// April, so the conversion is exact to within a few days of New Year.
func bsYear(t time.Time) int {
	t = t.In(nepal)
	if t.Month() > time.April || (t.Month() == time.April && t.Day() >= 14) {
		return t.Year() + 57
	}
	return t.Year() + 56
}

// checkBirthDate accepts a BS date in YYYY-MM-DD form, with ASCII or
// Devanagari digits, and refuses anyone clearly under 18. A provider who
// turns 18 this BS year passes here; the admin confirms age on the card.
func checkBirthDate(text string, now time.Time) (string, error) {
	invalid := apperr.BadRequest("invalid_date_of_birth", "enter your date of birth in Bikram Sambat as on your card, like 2050-04-15")
	var b strings.Builder
	for _, r := range text {
		if r >= '०' && r <= '९' {
			r = '0' + (r - '०')
		}
		if r == '/' || r == '.' {
			r = '-'
		}
		b.WriteRune(r)
	}
	parts := strings.Split(b.String(), "-")
	if len(parts) != 3 {
		return "", invalid
	}
	year, e1 := strconv.Atoi(parts[0])
	month, e2 := strconv.Atoi(parts[1])
	day, e3 := strconv.Atoi(parts[2])
	this := bsYear(now)
	if e1 != nil || e2 != nil || e3 != nil || month < 1 || month > 12 || day < 1 || day > 32 || year < this-maxAge || year > this {
		return "", invalid
	}
	if this-year < minAge {
		return "", apperr.BadRequest("too_young", "providers must be 18 or older")
	}
	return strconv.Itoa(year) + "-" + pad2(month) + "-" + pad2(day), nil
}

func pad2(n int) string {
	if n < 10 {
		return "0" + strconv.Itoa(n)
	}
	return strconv.Itoa(n)
}
