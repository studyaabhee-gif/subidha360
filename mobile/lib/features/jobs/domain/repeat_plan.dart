import '../../../core/l10n/tr.dart';
import 'provider_profile.dart';

/// How often a regular booking comes back.
enum RepeatEvery {
  weekly('weekly'),
  fortnightly('fortnightly'),
  monthly('monthly');

  const RepeatEvery(this.wire);

  final String wire;

  static RepeatEvery parse(String? s) =>
      values.firstWhere((e) => e.wire == s, orElse: () => weekly);

  String get label => switch (this) {
    weekly => tr('Every week'),
    fortnightly => tr('Every 2 weeks'),
    monthly => tr('Every month'),
  };
}

/// A regular booking: a finished job posted again on a schedule, two days
/// before each visit, with the usual provider asked first.
class RepeatPlan {
  const RepeatPlan({
    required this.id,
    required this.sourceJobId,
    required this.categoryId,
    required this.every,
    required this.slot,
    required this.nextDate,
    this.serviceId = '',
    this.description = '',
    this.address = '',
    this.providerId,
    this.provider,
    this.paused = false,
    this.pausedReason = '',
    this.lastJobId,
    this.posted = 0,
  });

  factory RepeatPlan.fromJson(Map<String, dynamic> json) => RepeatPlan(
    id: json['id'] as String,
    sourceJobId: json['source_job_id'] as String? ?? '',
    categoryId: (json['category_id'] as num?)?.toInt() ?? 0,
    serviceId: json['service_id'] as String? ?? '',
    description: json['description'] as String? ?? '',
    address: json['address'] as String? ?? '',
    every: RepeatEvery.parse(json['every'] as String?),
    slot: json['slot'] as String? ?? '',
    nextDate:
        DateTime.tryParse(json['next_date'] as String? ?? '') ?? DateTime.now(),
    providerId: json['provider_id'] as String?,
    provider: json['provider'] == null
        ? null
        : PublicProfile.fromJson(json['provider'] as Map<String, dynamic>),
    paused: json['paused'] as bool? ?? false,
    pausedReason: json['paused_reason'] as String? ?? '',
    lastJobId: json['last_job_id'] as String?,
    posted: (json['posted'] as num?)?.toInt() ?? 0,
  );

  final String id;
  final String sourceJobId;
  final int categoryId;
  final String serviceId;
  final String description;
  final String address;
  final RepeatEvery every;

  /// The two-hour window, such as "10-12".
  final String slot;

  /// The next visit not yet posted, as a date in Nepal.
  final DateTime nextDate;
  final String? providerId;
  final PublicProfile? provider;
  final bool paused;

  /// Why the app paused it, such as a service no longer offered. Empty when
  /// the customer paused it.
  final String pausedReason;
  final String? lastJobId;

  /// How many visits it has posted.
  final int posted;
}

/// How a saved provider stands right now.
enum SavedState {
  free('free'),
  busy('busy'),
  away('away');

  const SavedState(this.wire);

  final String wire;

  static SavedState parse(String? s) =>
      values.firstWhere((e) => e.wire == s, orElse: () => away);
}

/// A saved provider's state, and whether the customer asked to be told when
/// they are free.
class SavedStatus {
  const SavedStatus({
    required this.providerId,
    required this.state,
    this.watching = false,
  });

  factory SavedStatus.fromJson(Map<String, dynamic> json) => SavedStatus(
    providerId: json['provider_id'] as String,
    state: SavedState.parse(json['state'] as String?),
    watching: json['watching'] as bool? ?? false,
  );

  final String providerId;
  final SavedState state;
  final bool watching;
}

/// A provider's rank from their record, shown beside their rating.
enum ProviderRank {
  newcomer('new'),
  trusted('trusted'),
  topRated('top_rated');

  const ProviderRank(this.wire);

  final String wire;

  static ProviderRank? parse(String? s) {
    for (final r in values) {
      if (r.wire == s) return r;
    }
    return null;
  }

  String get label => switch (this) {
    newcomer => tr('New'),
    trusted => tr('Trusted'),
    topRated => tr('Top rated'),
  };

  /// What earns it, for the tooltip.
  String get meaning => switch (this) {
    newcomer => tr('Fewer than 5 jobs finished on Subidha360 so far'),
    trusted => tr('Verified, 5+ jobs and rated 4.3 or higher'),
    topRated => tr('Verified, 25+ jobs and rated 4.7 or higher'),
  };
}
