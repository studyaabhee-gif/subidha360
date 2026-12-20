typedef Json = Map<String, dynamic>;

int _int(Object? v) => (v as num?)?.toInt() ?? 0;
String _str(Object? v) => v as String? ?? '';
DateTime? _date(Object? v) => v == null ? null : DateTime.parse(v as String);

/// Identity check states, as the API sends them. Empty means not started.
abstract final class CheckStatus {
  static const none = '';
  static const pending = 'PENDING';
  static const approved = 'APPROVED';
  static const rejected = 'REJECTED';
}

/// Weekday keys the API uses, Sunday first as in Nepal's week.
const weekdays = ['sun', 'mon', 'tue', 'wed', 'thu', 'fri', 'sat'];

const weekdayNames = {
  'sun': 'Sunday',
  'mon': 'Monday',
  'tue': 'Tuesday',
  'wed': 'Wednesday',
  'thu': 'Thursday',
  'fri': 'Friday',
  'sat': 'Saturday',
};

class Availability {
  const Availability({required this.weekly, required this.daysOff});

  factory Availability.fromJson(Json j) => Availability(
    weekly: {
      for (final e in ((j['weekly'] as Json?) ?? const {}).entries)
        e.key: (e.value as List).cast<String>().toSet(),
    },
    daysOff: ((j['days_off'] as List?) ?? const []).cast<String>().toList(),
  );

  final Map<String, Set<String>> weekly;
  final List<String> daysOff;

  int get slotCount => weekly.values.fold(0, (n, s) => n + s.length);

  Json toJson() => {
    'weekly': {
      for (final e in weekly.entries)
        if (e.value.isNotEmpty) e.key: e.value.toList(),
    },
    'days_off': daysOff,
  };
}

/// The parts of the signed-in user that the provider tools need.
class MyProviderState {
  const MyProviderState({
    required this.id,
    required this.verified,
    required this.checkStatus,
    required this.checkReason,
    required this.availability,
    this.online = false,
    this.card = const CardDetails(),
    this.name = '',
    this.bio = '',
    this.police = const PoliceStatus(),
    this.selfie = const SelfieStatus(),
    this.categoryIds = const [],
  });

  factory MyProviderState.fromJson(Json j) {
    final v = j['verification'] as Json?;
    final p = j['provider_profile'] as Json?;
    return MyProviderState(
      police: PoliceStatus.fromJson(j['police_check'] as Json?),
      selfie: SelfieStatus.fromJson(j['selfie_check'] as Json?),
      online: p?['is_online'] == true,
      categoryIds: [
        for (final id in (p?['category_ids'] as List?) ?? const []) _int(id),
      ],
      name: _str(j['display_name']),
      bio: _str(p?['bio']),
      id: _str(j['id']),
      verified: j['is_verified'] == true,
      checkStatus: _str(v?['status']),
      checkReason: _str(v?['reason']),
      card: CardDetails.fromJson(v?['identity'] as Json?),
      availability: j['availability'] == null
          ? null
          : Availability.fromJson(j['availability'] as Json),
    );
  }

  final String id;
  final bool verified;
  final String checkStatus;
  final String checkReason;
  final Availability? availability;

  /// The card details sent with the last check, to fill the form again.
  final CardDetails card;

  /// Whether the provider is receiving job alerts.
  final bool online;
  final String name;
  final String bio;

  /// The police report behind the Police checked badge.
  final PoliceStatus police;

  /// The occasional fresh selfie that keeps the Verified badge.
  final SelfieStatus selfie;

  /// The services the provider offers.
  final List<int> categoryIds;
}

/// A provider's police clearance report check.
class PoliceStatus {
  const PoliceStatus({this.status = '', this.reason = '', this.validUntil});

  factory PoliceStatus.fromJson(Json? j) => PoliceStatus(
    status: _str(j?['status']),
    reason: _str(j?['reason']),
    validUntil: _date(j?['valid_until']),
  );

  /// PENDING, APPROVED or REJECTED for the latest report; empty if none.
  final String status;
  final String reason;

  /// The badge shows until then: a year from the date on the report.
  final DateTime? validUntil;

  bool get valid => validUntil?.isAfter(DateTime.now()) ?? false;

  /// Had a badge that has now run out.
  bool get expired => validUntil != null && !valid;

  /// Runs out within a month, so it is time to renew.
  bool get endingSoon =>
      valid && validUntil!.difference(DateTime.now()).inDays < 30;
}

/// Selfie check states, as the API sends them. Empty means nothing asked.
abstract final class SelfieState {
  static const asked = 'ASKED';
  static const pending = 'PENDING';
  static const rejected = 'REJECTED';
}

/// The occasional fresh selfie asked of verified providers.
class SelfieStatus {
  const SelfieStatus({
    this.status = '',
    this.reason = '',
    this.dueBy,
    this.paused = false,
  });

  factory SelfieStatus.fromJson(Json? j) => SelfieStatus(
    status: _str(j?['status']),
    reason: _str(j?['reason']),
    dueBy: _date(j?['due_by']),
    paused: j?['paused'] == true,
  );

  final String status;
  final String reason;
  final DateTime? dueBy;

  /// The badge is off until a new selfie passes.
  final bool paused;

  /// A selfie is wanted now.
  bool get needed =>
      status == SelfieState.asked || status == SelfieState.rejected;

  /// Worth showing: something is wanted, waiting, or the badge is paused.
  bool get showing => needed || paused || status == SelfieState.pending;
}

abstract final class DocumentKind {
  static const front = 'citizenship_front';
  static const back = 'citizenship_back';
  static const selfie = 'selfie_with_card';
  static const certificate = 'certificate';
  static const police = 'police_clearance';
}

/// The citizenship card details a provider types for their check.
class CardDetails {
  const CardDetails({
    this.fullName = '',
    this.number = '',
    this.dateOfBirth = '',
    this.district = '',
  });

  factory CardDetails.fromJson(Json? j) => CardDetails(
    fullName: _str(j?['full_name']),
    number: _str(j?['citizenship_number']),
    dateOfBirth: _str(j?['date_of_birth']),
    district: _str(j?['district']),
  );

  final String fullName;
  final String number;

  /// Bikram Sambat, as on the card: YYYY-MM-DD.
  final String dateOfBirth;
  final String district;

  Json toJson() => {
    'full_name': fullName,
    'citizenship_number': number,
    'date_of_birth': dateOfBirth,
    'district': district,
  };
}

class ProviderDocument {
  const ProviderDocument({
    required this.id,
    required this.kind,
    required this.label,
    required this.type,
    required this.createdAt,
  });

  factory ProviderDocument.fromJson(Json j) => ProviderDocument(
    id: _str(j['id']),
    kind: _str(j['kind']),
    label: _str(j['label']),
    type: _str(j['type']),
    createdAt: _date(j['created_at'])!,
  );

  final String id;
  final String kind;
  final String label;
  final String type;
  final DateTime createdAt;

  bool get isImage => type.startsWith('image/');
}

class GalleryPhoto {
  const GalleryPhoto({required this.id, required this.caption, this.before});

  factory GalleryPhoto.fromJson(Json j) => GalleryPhoto(
    id: _str(j['id']),
    caption: _str(j['caption']),
    before: switch (j['before']) {
      final String s when s.isNotEmpty => s,
      _ => null,
    },
  );

  final String id;
  final String caption;

  /// The photo this one is the "after" of, if it is one of a pair.
  final String? before;
}

abstract final class PayoutMethod {
  static const bank = 'bank';
  static const esewa = 'esewa';
  static const khalti = 'khalti';
}

class PayoutDestination {
  const PayoutDestination({
    required this.method,
    this.bankName = '',
    this.accountName = '',
    this.accountNumber = '',
    this.walletId = '',
  });

  factory PayoutDestination.fromJson(Json j) => PayoutDestination(
    method: _str(j['method']),
    bankName: _str(j['bank_name']),
    accountName: _str(j['account_name']),
    accountNumber: _str(j['account_number']),
    walletId: _str(j['wallet_id']),
  );

  final String method;
  final String bankName;
  final String accountName;
  final String accountNumber;
  final String walletId;

  Json toJson() => {
    'method': method,
    if (bankName.isNotEmpty) 'bank_name': bankName,
    if (accountName.isNotEmpty) 'account_name': accountName,
    if (accountNumber.isNotEmpty) 'account_number': accountNumber,
    if (walletId.isNotEmpty) 'wallet_id': walletId,
  };

  /// "eSewa 9812345678" or "NIC Asia ••••8901".
  String get summary => switch (method) {
    PayoutMethod.esewa => 'eSewa $walletId',
    PayoutMethod.khalti => 'Khalti $walletId',
    _ =>
      '$bankName ••••${accountNumber.length > 4 ? accountNumber.substring(accountNumber.length - 4) : accountNumber}',
  };
}

abstract final class WithdrawalStatus {
  static const pending = 'PENDING';
  static const paid = 'PAID';
  static const rejected = 'REJECTED';
}

class Withdrawal {
  const Withdrawal({
    required this.id,
    required this.userId,
    required this.amountPaisa,
    required this.destination,
    required this.status,
    required this.reference,
    required this.reason,
    required this.createdAt,
    required this.decidedAt,
  });

  factory Withdrawal.fromJson(Json j) => Withdrawal(
    id: _str(j['id']),
    userId: _str(j['user_id']),
    amountPaisa: _int(j['amount_paisa']),
    destination: PayoutDestination.fromJson(j['destination'] as Json),
    status: _str(j['status']),
    reference: _str(j['reference']),
    reason: _str(j['reason']),
    createdAt: _date(j['created_at'])!,
    decidedAt: _date(j['decided_at']),
  );

  final String id;
  final String userId;
  final int amountPaisa;
  final PayoutDestination destination;
  final String status;
  final String reference;
  final String reason;
  final DateTime createdAt;
  final DateTime? decidedAt;
}

class EarningsMonth {
  const EarningsMonth({
    required this.month,
    required this.earnedPaisa,
    required this.jobs,
  });

  factory EarningsMonth.fromJson(Json j) => EarningsMonth(
    month: _str(j['month']),
    earnedPaisa: _int(j['earned_paisa']),
    jobs: _int(j['jobs']),
  );

  /// "2026-11".
  final String month;
  final int earnedPaisa;
  final int jobs;
}

class JobPayment {
  const JobPayment({
    required this.jobId,
    required this.categoryId,
    required this.pricePaisa,
    required this.earnedPaisa,
    required this.commissionPaisa,
    required this.at,
  });

  factory JobPayment.fromJson(Json j) => JobPayment(
    jobId: _str(j['job_id']),
    categoryId: _int(j['category_id']),
    pricePaisa: _int(j['price_paisa']),
    earnedPaisa: _int(j['earned_paisa']),
    commissionPaisa: _int(j['commission_paisa']),
    at: _date(j['at'])!,
  );

  final String jobId;
  final int categoryId;
  final int pricePaisa;
  final int earnedPaisa;
  final int commissionPaisa;
  final DateTime at;
}

class Earnings {
  const Earnings({
    required this.availablePaisa,
    required this.onHoldPaisa,
    required this.withdrawingPaisa,
    required this.totalEarnedPaisa,
    required this.thisMonthPaisa,
    required this.commissionPaidPaisa,
    required this.jobsPaid,
    required this.verified,
    required this.minWithdrawalPaisa,
    required this.months,
    required this.payments,
    required this.withdrawals,
  });

  factory Earnings.fromJson(Json j) => Earnings(
    availablePaisa: _int(j['available_paisa']),
    onHoldPaisa: _int(j['on_hold_paisa']),
    withdrawingPaisa: _int(j['withdrawing_paisa']),
    totalEarnedPaisa: _int(j['total_earned_paisa']),
    thisMonthPaisa: _int(j['this_month_paisa']),
    commissionPaidPaisa: _int(j['commission_paid_paisa']),
    jobsPaid: _int(j['jobs_paid']),
    verified: j['verified'] == true,
    minWithdrawalPaisa: _int(j['min_withdrawal_paisa']),
    months: [
      for (final m in (j['months'] as List?) ?? const [])
        EarningsMonth.fromJson(m as Json),
    ],
    payments: [
      for (final p in (j['payments'] as List?) ?? const [])
        JobPayment.fromJson(p as Json),
    ],
    withdrawals: [
      for (final w in (j['withdrawals'] as List?) ?? const [])
        Withdrawal.fromJson(w as Json),
    ],
  );

  final int availablePaisa;
  final int onHoldPaisa;
  final int withdrawingPaisa;
  final int totalEarnedPaisa;
  final int thisMonthPaisa;
  final int commissionPaidPaisa;
  final int jobsPaid;
  final bool verified;
  final int minWithdrawalPaisa;
  final List<EarningsMonth> months;
  final List<JobPayment> payments;
  final List<Withdrawal> withdrawals;

  bool get hasWaitingWithdrawal =>
      withdrawals.any((w) => w.status == WithdrawalStatus.pending);
}

/// A price a provider saved to reuse when bidding.
class QuoteTemplate {
  const QuoteTemplate({
    required this.id,
    required this.title,
    required this.amountPaisa,
    this.categoryId = 0,
    this.partsIncluded = false,
    this.note = '',
  });

  factory QuoteTemplate.fromJson(Json j) => QuoteTemplate(
    id: _str(j['id']),
    title: _str(j['title']),
    categoryId: _int(j['category_id']),
    amountPaisa: _int(j['amount_paisa']),
    partsIncluded: j['parts_included'] == true,
    note: _str(j['note']),
  );

  Json toJson() => {
    'title': title,
    if (categoryId != 0) 'category_id': categoryId,
    'amount_paisa': amountPaisa,
    'parts_included': partsIncluded,
    if (note.isNotEmpty) 'note': note,
  };

  final String id;
  final String title;

  /// 0 means it suits any service.
  final int categoryId;
  final int amountPaisa;
  final bool partsIncluded;
  final String note;

  /// Whether it is offered when bidding on a job in [category].
  bool suits(int category) => categoryId == 0 || categoryId == category;
}

/// The most quote templates a provider can keep. Matches the server.
const maxQuoteTemplates = 20;
