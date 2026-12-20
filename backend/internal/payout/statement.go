package payout

import (
	"bytes"
	"context"
	"crypto/hmac"
	"crypto/sha256"
	_ "embed"
	"encoding/hex"
	"fmt"
	"net/http"
	"net/url"
	"slices"
	"strconv"
	"strings"
	"time"
	"unicode/utf8"

	"github.com/go-pdf/fpdf"
	"go.mongodb.org/mongo-driver/v2/bson"
	"go.mongodb.org/mongo-driver/v2/mongo/options"

	"subidha360/backend/internal/apperr"
	"subidha360/backend/internal/auth"
	"subidha360/backend/internal/catalog"
	"subidha360/backend/internal/platform/httpx"
)

// A monthly earnings statement is a PDF of the payments released to a
// provider in one month, Nepal time, and the withdrawals sent to them. It
// is built from the same ledger entries as the earnings screen, so the two
// always agree.

//go:embed fonts/Poppins-Medium.ttf
var fontRegular []byte

//go:embed fonts/Poppins-SemiBold.ttf
var fontBold []byte

const (
	// statementMonths is how far back statements go.
	statementMonths = 36
	// linkLife is how long a download link works.
	linkLife = 10 * time.Minute
)

var errBadMonth = apperr.BadRequest("invalid_month", "choose a month in the last three years, written as YYYY-MM")

// statementMonth reads "2026-11" as the first moment of that month in Nepal,
// refusing months in the future or too long ago.
func statementMonth(month string, now time.Time) (time.Time, error) {
	m, err := time.ParseInLocation("2006-01", month, nepal)
	if err != nil {
		return time.Time{}, errBadMonth
	}
	n := now.In(nepal)
	this := time.Date(n.Year(), n.Month(), 1, 0, 0, 0, 0, nepal)
	if m.After(this) || m.Before(this.AddDate(0, -statementMonths, 0)) {
		return time.Time{}, errBadMonth
	}
	return m, nil
}

type statementLine struct {
	At         time.Time
	JobID      string
	Service    string
	What       string
	Price      int64
	Commission int64
	Earned     int64
}

type statement struct {
	Name, Phone, UserID string
	Month               time.Time
	Issued              time.Time
	Lines               []statementLine
	Withdrawals         []Withdrawal
}

func (st *statement) totals() (price, commission, earned, withdrawn int64) {
	for _, l := range st.Lines {
		price += l.Price
		commission += l.Commission
		earned += l.Earned
	}
	for _, w := range st.Withdrawals {
		withdrawn += w.Amount
	}
	return
}

func (s *Service) statement(ctx context.Context, userID string, month time.Time) (*statement, error) {
	u, err := s.users.Get(ctx, userID)
	if err != nil {
		return nil, err
	}
	end := month.AddDate(0, 1, 0)
	rows, err := s.payoutRows(ctx, userID, bson.M{"$gte": month.UTC(), "$lt": end.UTC()})
	if err != nil {
		return nil, err
	}
	st := &statement{Name: u.DisplayName, Phone: u.PhoneNumber, UserID: u.ID, Month: month, Issued: s.now()}
	// Oldest first, as a statement reads.
	for i := len(rows) - 1; i >= 0; i-- {
		r := rows[i]
		l := statementLine{At: r.CreatedAt, JobID: r.JobID, Earned: r.Amount, Commission: r.commission()}
		if len(r.Job) > 0 {
			l.Service = catalog.CategoryName(r.Job[0].CategoryID)
			l.What = r.Job[0].Description
			l.Price = r.Job[0].EscrowAmount
		}
		st.Lines = append(st.Lines, l)
	}
	cur, err := s.rows.Find(ctx, bson.M{
		"user_id": userID, "status": StatusPaid,
		"decided_at": bson.M{"$gte": month.UTC(), "$lt": end.UTC()},
	}, options.Find().SetSort(bson.D{{Key: "decided_at", Value: 1}}))
	if err != nil {
		return nil, fmt.Errorf("find withdrawals: %w", err)
	}
	if err := cur.All(ctx, &st.Withdrawals); err != nil {
		return nil, fmt.Errorf("read withdrawals: %w", err)
	}
	return st, nil
}

// Statement builds the PDF for one month, given as YYYY-MM.
func (s *Service) Statement(ctx context.Context, userID, month string) ([]byte, error) {
	m, err := statementMonth(month, s.now())
	if err != nil {
		return nil, err
	}
	st, err := s.statement(ctx, userID, m)
	if err != nil {
		return nil, err
	}
	return st.pdf()
}

func day(t time.Time) string { return t.In(nepal).Format("2 Jan 2006") }

// fit shortens text to a width, so a long description never runs into the
// next column.
func fit(pdf *fpdf.Fpdf, text string, width float64) string {
	if pdf.GetStringWidth(text) <= width {
		return text
	}
	for utf8.RuneCountInString(text) > 1 && pdf.GetStringWidth(text+"...") > width {
		r := []rune(text)
		text = string(r[:len(r)-1])
	}
	return text + "..."
}

func shortRef(id string) string {
	if len(id) > 8 {
		id = id[:8]
	}
	return "#" + id
}

func (st *statement) pdf() ([]byte, error) {
	const family = "Poppins"
	ink := [3]int{17, 24, 39}
	muted := [3]int{100, 106, 120}
	brand := [3]int{27, 86, 158}
	line := [3]int{220, 224, 230}
	shade := [3]int{243, 245, 248}

	pdf := fpdf.New("P", "mm", "A4", "")
	pdf.SetMargins(15, 16, 15)
	pdf.SetAutoPageBreak(true, 22)
	pdf.AddUTF8FontFromBytes(family, "", fontRegular)
	pdf.AddUTF8FontFromBytes(family, "B", fontBold)
	pdf.SetTitle(fmt.Sprintf("Subidha360 earnings statement, %s", st.Month.Format("January 2006")), true)
	pdf.SetAuthor("Subidha360", true)
	pdf.AliasNbPages("")
	color := func(c [3]int) { pdf.SetTextColor(c[0], c[1], c[2]) }
	pdf.SetFooterFunc(func() {
		pdf.SetY(-16)
		pdf.SetFont(family, "", 7.5)
		color(muted)
		pdf.CellFormat(150, 4, fmt.Sprintf("Subidha360 earnings statement, %s. Issued %s.",
			st.Month.Format("January 2006"), day(st.Issued)), "", 0, "L", false, 0, "")
		pdf.CellFormat(0, 4, fmt.Sprintf("Page %d of {nb}", pdf.PageNo()), "", 0, "R", false, 0, "")
	})
	pdf.AddPage()

	// Heading.
	pdf.SetFont(family, "B", 18)
	color(brand)
	pdf.CellFormat(90, 9, "Subidha360", "", 0, "L", false, 0, "")
	pdf.SetFont(family, "B", 13)
	color(ink)
	pdf.CellFormat(0, 9, "Earnings statement", "", 1, "R", false, 0, "")
	pdf.SetFont(family, "", 10)
	color(muted)
	pdf.CellFormat(90, 5, "Home services in Nepal", "", 0, "L", false, 0, "")
	pdf.CellFormat(0, 5, st.Month.Format("January 2006"), "", 1, "R", false, 0, "")
	pdf.Ln(4)
	pdf.SetDrawColor(line[0], line[1], line[2])
	pdf.Line(15, pdf.GetY(), 195, pdf.GetY())
	pdf.Ln(5)

	// Who and when.
	last := st.Month.AddDate(0, 1, -1)
	name := st.Name
	if name == "" {
		name = "Provider"
	}
	facts := [][2]string{
		{"Provider", name},
		{"Phone", st.Phone},
		{"Account", shortRef(st.UserID)},
		{"Period", fmt.Sprintf("%s to %s, Nepal time", day(st.Month), day(last))},
	}
	for _, f := range facts {
		pdf.SetFont(family, "", 9.5)
		color(muted)
		pdf.CellFormat(28, 5.5, f[0], "", 0, "L", false, 0, "")
		pdf.SetFont(family, "B", 9.5)
		color(ink)
		pdf.CellFormat(0, 5.5, visual(f[1]), "", 1, "L", false, 0, "")
	}
	pdf.Ln(5)

	// Summary.
	price, commission, earned, withdrawn := st.totals()
	boxes := [][2]string{
		{"Jobs paid", strconv.Itoa(len(st.Lines))},
		{"Job value", "Rs " + rupees(price)},
		{"Platform fee", "Rs " + rupees(commission)},
		{"You received", "Rs " + rupees(earned)},
	}
	const boxW = (180 + 3) / 4.0
	y := pdf.GetY()
	for i, b := range boxes {
		x := 15 + float64(i)*boxW
		pdf.SetFillColor(shade[0], shade[1], shade[2])
		pdf.Rect(x, y, boxW-3, 17, "F")
		pdf.SetXY(x+3, y+2.5)
		pdf.SetFont(family, "", 8.5)
		color(muted)
		pdf.CellFormat(boxW-9, 4.5, b[0], "", 2, "L", false, 0, "")
		pdf.SetX(x + 3)
		pdf.SetFont(family, "B", 12)
		if i == len(boxes)-1 {
			color(brand)
		} else {
			color(ink)
		}
		pdf.CellFormat(boxW-9, 7, b[1], "", 0, "L", false, 0, "")
	}
	pdf.SetXY(15, y+21)
	pdf.SetFont(family, "", 9.5)
	color(ink)
	pdf.CellFormat(0, 5, fmt.Sprintf("Withdrawals sent to you this month: Rs %s", rupees(withdrawn)), "", 1, "L", false, 0, "")
	pdf.Ln(5)

	// Payments.
	heading := func(text string) {
		pdf.SetFont(family, "B", 11.5)
		color(ink)
		pdf.CellFormat(0, 7, text, "", 1, "L", false, 0, "")
	}
	type col struct {
		title string
		w     float64
		align string
	}
	header := func(cols []col) {
		pdf.SetFont(family, "B", 8.5)
		color(muted)
		pdf.SetFillColor(shade[0], shade[1], shade[2])
		for _, c := range cols {
			pdf.CellFormat(c.w, 7, c.title, "", 0, c.align, true, 0, "")
		}
		pdf.Ln(-1)
	}
	row := func(cols []col, values []string, bold bool) {
		style := ""
		if bold {
			style = "B"
		}
		pdf.SetFont(family, style, 8.5)
		color(ink)
		for i, c := range cols {
			pdf.CellFormat(c.w, 6.5, fit(pdf, visual(values[i]), c.w-2), "B", 0, c.align, false, 0, "")
		}
		pdf.Ln(-1)
	}

	heading("Payments released to you")
	pay := []col{
		{"Date", 22, "L"}, {"Job", 60, "L"}, {"Service", 30, "L"},
		{"Job price", 22, "R"}, {"Fee", 20, "R"}, {"You received", 26, "R"},
	}
	pdf.SetDrawColor(line[0], line[1], line[2])
	if len(st.Lines) == 0 {
		pdf.SetFont(family, "", 9.5)
		color(muted)
		pdf.CellFormat(0, 7, "No payments were released to you this month.", "", 1, "L", false, 0, "")
	} else {
		header(pay)
		for _, l := range st.Lines {
			if pdf.GetY() > 265 {
				pdf.AddPage()
				header(pay)
			}
			what := shortRef(l.JobID)
			if l.What != "" {
				what += " " + l.What
			}
			row(pay, []string{
				day(l.At), what, l.Service,
				rupees(l.Price), rupees(l.Commission), rupees(l.Earned),
			}, false)
		}
		row(pay, []string{"Total", "", "", rupees(price), rupees(commission), rupees(earned)}, true)
	}
	pdf.Ln(6)

	heading("Withdrawals sent to you")
	out := []col{{"Date sent", 30, "L"}, {"To", 50, "L"}, {"Reference", 70, "L"}, {"Amount", 30, "R"}}
	if len(st.Withdrawals) == 0 {
		pdf.SetFont(family, "", 9.5)
		color(muted)
		pdf.CellFormat(0, 7, "No withdrawals were sent to you this month.", "", 1, "L", false, 0, "")
	} else {
		header(out)
		for _, w := range st.Withdrawals {
			sent := w.CreatedAt
			if w.DecidedAt != nil {
				sent = *w.DecidedAt
			}
			to := methodName(w.Destination.Method)
			if w.Destination.Method == MethodBank && w.Destination.BankName != "" {
				to = w.Destination.BankName
			}
			row(out, []string{day(sent), to, w.Reference, rupees(w.Amount)}, false)
		}
		row(out, []string{"Total", "", "", rupees(withdrawn)}, true)
	}
	pdf.Ln(8)

	pdf.SetFont(family, "", 8)
	color(muted)
	pdf.MultiCell(0, 4.2, "All amounts are in Nepali rupees. Job price is what the customer paid into "+
		"Subidha360's holding account for the job. The platform fee is taken when the payment is "+
		"released to you, and You received is what reached your Subidha360 wallet. Where a dispute "+
		"was settled with a split, you received only your share. This statement is for your records "+
		"and is not a tax invoice.", "", "L", false)

	var buf bytes.Buffer
	if err := pdf.Output(&buf); err != nil {
		return nil, fmt.Errorf("write statement: %w", err)
	}
	return buf.Bytes(), nil
}

// SetLinkSecret sets the key that signs statement download links.
func (s *Service) SetLinkSecret(secret string) { s.linkSecret = secret }

func (s *Service) signStatement(userID, month string, exp int64) string {
	mac := hmac.New(sha256.New, []byte("earnings-statement:"+s.linkSecret))
	fmt.Fprintf(mac, "%s|%s|%d", userID, month, exp)
	return hex.EncodeToString(mac.Sum(nil))
}

// statementRoutes registers the statement endpoints. A phone opens the PDF
// in its browser, which cannot send a login token, so the app first asks for
// a short-lived signed link.
func (s *Service) statementRoutes(mux *http.ServeMux, a *auth.Service) {
	mux.Handle("GET /v1/me/earnings/statement-link", a.Require(s.handleStatementLink))
	mux.HandleFunc("GET /v1/statements/{month}", s.handleStatement)
}

func (s *Service) handleStatementLink(w http.ResponseWriter, r *http.Request) {
	month := r.URL.Query().Get("month")
	if _, err := statementMonth(month, s.now()); err != nil {
		httpx.Error(w, err)
		return
	}
	userID := auth.UserID(r.Context())
	expires := s.now().Add(linkLife)
	q := url.Values{}
	q.Set("u", userID)
	q.Set("exp", strconv.FormatInt(expires.Unix(), 10))
	q.Set("sig", s.signStatement(userID, month, expires.Unix()))
	httpx.JSON(w, http.StatusOK, map[string]any{
		"path":       "/v1/statements/" + month + "?" + q.Encode(),
		"expires_at": expires,
	})
}

func (s *Service) handleStatement(w http.ResponseWriter, r *http.Request) {
	month := r.PathValue("month")
	q := r.URL.Query()
	userID := q.Get("u")
	exp, err := strconv.ParseInt(q.Get("exp"), 10, 64)
	if err != nil || s.now().Unix() > exp ||
		!hmac.Equal([]byte(q.Get("sig")), []byte(s.signStatement(userID, month, exp))) {
		httpx.Error(w, apperr.Forbidden("link_expired", "this download link has expired; open the statement again from the app"))
		return
	}
	data, err := s.Statement(r.Context(), userID, month)
	if err != nil {
		httpx.Error(w, err)
		return
	}
	w.Header().Set("Content-Type", "application/pdf")
	w.Header().Set("Content-Disposition", fmt.Sprintf(`attachment; filename="subidha360-earnings-%s.pdf"`, month))
	w.Header().Set("Cache-Control", "private, no-store")
	_, _ = w.Write(data)
}

// Devanagari code points that matter for the vowel-sign reorder below.
const (
	vowelSignI = '\u093F' // ि, written before the consonant it follows
	nukta      = '\u093C'
	virama     = '\u094D'
)

func consonant(r rune) bool {
	return (r >= '\u0915' && r <= '\u0939') || (r >= '\u0958' && r <= '\u095F')
}

// visual puts each ि before the consonant cluster it belongs to. The PDF
// library draws code points in order without shaping, so "शिव" would
// otherwise print as "शवि". Conjuncts still show their virama, which reads
// plainly, if not as neatly as shaped text.
func visual(s string) string {
	if !strings.ContainsRune(s, vowelSignI) {
		return s
	}
	out := make([]rune, 0, len(s))
	for _, r := range s {
		if r != vowelSignI {
			out = append(out, r)
			continue
		}
		// Walk back over the cluster: consonant, nukta, then any
		// "consonant virama" pairs before it.
		start := len(out)
		if start > 0 && out[start-1] == nukta {
			start--
		}
		if start > 0 && consonant(out[start-1]) {
			start--
			for start >= 2 && out[start-1] == virama && consonant(out[start-2]) {
				start -= 2
			}
		}
		out = slices.Insert(out, start, r)
	}
	return string(out)
}
