package user

// Provider ranks, shown next to the name on bids and profiles. They come
// from the record alone, so they change as soon as a job or review does.
const (
	// RankNew is a provider with fewer than TrustedJobs finished jobs.
	RankNew = "new"
	// RankTrusted is a verified provider with a steady record.
	RankTrusted = "trusted"
	// RankTopRated is a verified provider with a long, excellent record.
	RankTopRated = "top_rated"
)

// The thresholds behind the ranks.
const (
	TrustedJobs     = 5
	TrustedReviews  = 3
	TrustedRating   = 4.3
	TopRatedJobs    = 25
	TopRatedReviews = 10
	TopRatedRating  = 4.7
)

// Rank places a provider. A provider past New whose rating is below the
// Trusted bar gets no rank, rather than one that reads as a warning.
func (u *User) Rank() string {
	if u.JobsCompleted < TrustedJobs {
		return RankNew
	}
	if !u.IsVerified || u.RatingCount == 0 {
		return ""
	}
	avg := float64(u.RatingSum) / float64(u.RatingCount)
	switch {
	case u.JobsCompleted >= TopRatedJobs && u.RatingCount >= TopRatedReviews && avg >= TopRatedRating:
		return RankTopRated
	case u.RatingCount >= TrustedReviews && avg >= TrustedRating:
		return RankTrusted
	}
	return ""
}
