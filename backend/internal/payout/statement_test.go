package payout

import (
	"bytes"
	"fmt"
	"os"
	"testing"
	"time"
)

func TestStatementMonth(t *testing.T) {
	now := time.Date(2026, 12, 18, 6, 0, 0, 0, time.UTC)
	for _, ok := range []string{"2026-12", "2026-01", "2024-01"} {
		if _, err := statementMonth(ok, now); err != nil {
			t.Errorf("%s refused: %v", ok, err)
		}
	}
	for _, bad := range []string{"", "2027-01", "2023-11", "2026-13", "26-11", "2026-1"} {
		if _, err := statementMonth(bad, now); err == nil {
			t.Errorf("%q accepted", bad)
		}
	}
}

// TestStatementPDF renders a long statement with a Devanagari name. Set
// STATEMENT_OUT to a file path to look at the result.
func TestStatementPDF(t *testing.T) {
	month := time.Date(2026, 11, 1, 0, 0, 0, 0, nepal)
	st := &statement{Name: "शिव किरण श्रेष्ठ", Phone: "+9779812345678", UserID: "4b1f0c2e-aaaa-bbbb",
		Month: month, Issued: month.AddDate(0, 1, 17)}
	for i := range 40 {
		st.Lines = append(st.Lines, statementLine{
			At: month.Add(time.Duration(i) * 17 * time.Hour), JobID: fmt.Sprintf("9c%06d-job", i),
			Service: "Plumbing", What: "Kitchen tap is leaking and the pipe under the sink needs replacing soon",
			Price: 250000, Commission: 25000, Earned: 225000,
		})
	}
	decided := month.AddDate(0, 0, 20)
	st.Withdrawals = []Withdrawal{{Amount: 500000, Reference: "ESW-7781230", DecidedAt: &decided,
		Destination: Destination{Method: MethodESewa}}}
	data, err := st.pdf()
	if err != nil {
		t.Fatal(err)
	}
	if !bytes.HasPrefix(data, []byte("%PDF")) {
		t.Fatal("not a PDF")
	}
	if out := os.Getenv("STATEMENT_OUT"); out != "" {
		_ = os.WriteFile(out, data, 0o644)
	}
	empty := &statement{Name: "Sita", Month: month, Issued: month}
	if _, err := empty.pdf(); err != nil {
		t.Fatal(err)
	}
}

func TestVisualVowelSign(t *testing.T) {
	for in, want := range map[string]string{
		"शिव":      "िशव",
		"किरण":     "िकरण",
		"राम":      "राम",
		"स्थिति":   "ि" + "स्थ" + "ित",
		"Plumbing": "Plumbing",
		"ड़ि":      "िड़",
		"ि alone":  "ि alone",
	} {
		if got := visual(in); got != want {
			t.Errorf("visual(%q) = %q, want %q", in, got, want)
		}
	}
}
