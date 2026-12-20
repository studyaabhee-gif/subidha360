/// A provider's private rating of the customer on a job. Customers never
/// see it; it helps the team keep providers safe.
class CustomerRating {
  const CustomerRating({
    required this.rating,
    this.tags = const [],
    this.note = '',
  });

  factory CustomerRating.fromJson(Map<String, dynamic> j) => CustomerRating(
    rating: (j['rating'] as num?)?.toInt() ?? 0,
    tags: ((j['tags'] as List?) ?? const []).cast<String>(),
    note: j['note'] as String? ?? '',
  );

  final int rating;
  final List<String> tags;
  final String note;

  Map<String, dynamic> toJson() => {
    'rating': rating,
    'tags': tags,
    'note': note,
  };
}

/// The problems a provider can report, as the API names them, in order.
const customerProblems = {
  'no_show': 'Not home at the agreed time',
  'different_job': 'Job was different from the post',
  'rude': 'Rude or abusive',
  'unsafe': 'Felt unsafe',
  'off_platform': 'Asked to pay outside the app',
};
