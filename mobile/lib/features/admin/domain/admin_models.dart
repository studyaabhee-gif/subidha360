/// Read-only shapes for the back office. Hand-written rather than generated,
/// because admins only ever read these and never send them back.
library;

typedef Json = Map<String, dynamic>;

int _int(Object? v) => (v as num?)?.toInt() ?? 0;
double _double(Object? v) => (v as num?)?.toDouble() ?? 0;
String _str(Object? v) => v as String? ?? '';
DateTime? _date(Object? v) => v == null ? null : DateTime.parse(v as String);

/// How long since [since], such as "45 min", "5 h" or "2 days 3 h".
String waitLabel(DateTime since, [DateTime? now]) {
  final d = (now ?? DateTime.now()).difference(since.toLocal());
  if (d.inMinutes < 60) return '${d.inMinutes.clamp(0, 59)} min';
  if (d.inHours < 24) return '${d.inHours} h';
  final days = d.inDays;
  final hours = d.inHours - days * 24;
  return '$days ${days == 1 ? 'day' : 'days'}${hours > 0 ? ' $hours h' : ''}';
}

List<T> _list<T>(Object? v, T Function(Json) f) =>
    ((v as List?) ?? const []).map((e) => f(e as Json)).toList();

class PageOf<T> {
  const PageOf({
    required this.items,
    required this.page,
    required this.hasMore,
  });

  factory PageOf.fromJson(Json j, T Function(Json) item) => PageOf(
    items: _list(j['items'], item),
    page: _int(j['page']),
    hasMore: j['has_more'] == true,
  );

  final List<T> items;
  final int page;
  final bool hasMore;
}

class Person {
  const Person({required this.id, required this.name, required this.phone});

  factory Person.fromJson(Json? j) => Person(
    id: _str(j?['id']),
    name: _str(j?['name']),
    phone: _str(j?['phone']),
  );

  final String id;
  final String name;
  final String phone;

  String get label => name.isNotEmpty
      ? name
      : phone.isNotEmpty
      ? phone
      : 'Unknown';
}

class Suspension {
  const Suspension({required this.reason, required this.by, required this.at});

  factory Suspension.fromJson(Json j) => Suspension(
    reason: _str(j['reason']),
    by: _str(j['by']),
    at: _date(j['at'])!,
  );

  final String reason;
  final String by;
  final DateTime at;
}

class UserRow {
  const UserRow({
    required this.id,
    required this.phone,
    required this.name,
    required this.isProvider,
    required this.isVerified,
    required this.isAdmin,
    required this.suspension,
    required this.check,
    required this.online,
    required this.rating,
    required this.reviewCount,
    required this.jobsCompleted,
    required this.createdAt,
    this.checkSubmittedAt,
    this.police = '',
    this.selfie = '',
  });

  factory UserRow.fromJson(Json j) => UserRow(
    police: _str(j['police']),
    selfie: _str(j['selfie']),
    checkSubmittedAt: _date(j['check_submitted_at']),
    id: _str(j['id']),
    phone: _str(j['phone']),
    name: _str(j['name']),
    isProvider: j['is_provider'] == true,
    isVerified: j['is_verified'] == true,
    isAdmin: j['is_admin'] == true,
    suspension: j['suspension'] == null
        ? null
        : Suspension.fromJson(j['suspension'] as Json),
    check: _str(j['check']),
    online: j['online'] == true,
    rating: _double(j['rating']),
    reviewCount: _int(j['review_count']),
    jobsCompleted: _int(j['jobs_completed']),
    createdAt: _date(j['created_at'])!,
  );

  final String id;
  final String phone;
  final String name;
  final bool isProvider;
  final bool isVerified;
  final bool isAdmin;
  final Suspension? suspension;

  /// Identity check: "", PENDING, APPROVED or REJECTED.
  final String check;

  /// When a waiting check was sent.
  final DateTime? checkSubmittedAt;

  /// Police report and selfie check statuses, empty when there is none.
  final String police;
  final String selfie;
  final bool online;
  final double rating;
  final int reviewCount;
  final int jobsCompleted;
  final DateTime createdAt;

  String get label => name.isNotEmpty ? name : 'No name yet';
}

class ProviderProfileInfo {
  const ProviderProfileInfo({
    required this.categoryIds,
    required this.bio,
    required this.yearsExperience,
  });

  factory ProviderProfileInfo.fromJson(Json j) => ProviderProfileInfo(
    categoryIds: ((j['category_ids'] as List?) ?? const [])
        .map((e) => (e as num).toInt())
        .toList(),
    bio: _str(j['bio']),
    yearsExperience: _int(j['years_experience']),
  );

  final List<int> categoryIds;
  final String bio;
  final int yearsExperience;
}

class ReviewRow {
  const ReviewRow({
    required this.jobId,
    required this.rating,
    required this.tags,
    required this.comment,
    required this.createdAt,
  });

  factory ReviewRow.fromJson(Json j) => ReviewRow(
    jobId: _str(j['job_id']),
    rating: _int(j['rating']),
    tags: ((j['tags'] as List?) ?? const []).cast<String>(),
    comment: _str(j['comment']),
    createdAt: _date(j['created_at'])!,
  );

  final String jobId;
  final int rating;
  final List<String> tags;
  final String comment;
  final DateTime createdAt;
}

class UserDetail {
  const UserDetail({
    required this.user,
    required this.profile,
    required this.balancePaisa,
    required this.activeJobs,
    required this.jobs,
    required this.transactions,
    required this.reviews,
    required this.actions,
    required this.checkReason,
    required this.checkSubmittedAt,
    required this.documents,
    this.card,
    this.checklist = const [],
    this.checkItems = const [],
    this.identityMatches = const [],
    this.linkedAccounts = const [],
    required this.withdrawals,
    required this.availability,
    required this.risk,
    required this.flags,
    this.police,
    this.selfie,
    this.customerRatings = const [],
  });

  factory UserDetail.fromJson(Json j) => UserDetail(
    police: j['police_check'] == null
        ? null
        : PoliceCheckInfo.fromJson(j['police_check'] as Json),
    selfie: j['selfie_check'] == null
        ? null
        : SelfieCheckInfo.fromJson(j['selfie_check'] as Json),
    customerRatings: _list(j['customer_ratings'], CustomerRatingRow.fromJson),
    risk: (j['risk'] as Json?) ?? const {},
    flags: ((j['flags'] as List?) ?? const []).cast<Json>(),
    checkReason: _str((j['verification'] as Json?)?['reason']),
    checkSubmittedAt: _date((j['verification'] as Json?)?['submitted_at']),
    card: CardInfo.fromJson((j['verification'] as Json?)?['identity'] as Json?),
    checklist: ((j['verification'] as Json?)?['checklist'] as List? ?? const [])
        .cast<String>(),
    checkItems: ((j['check_items'] as List?) ?? const []).cast<String>(),
    identityMatches: _list(j['identity_matches'], IdentityMatch.fromJson),
    linkedAccounts: _list(j['linked_accounts'], LinkedAccount.fromJson),
    documents: _list(j['documents'], AdminDocument.fromJson)
      ..sort((a, b) => a.order.compareTo(b.order)),
    withdrawals: _list(j['withdrawals'], WithdrawalRow.fromJson),
    availability: j['availability'] as Json?,
    user: UserRow.fromJson(j['user'] as Json),
    profile: j['provider_profile'] == null
        ? null
        : ProviderProfileInfo.fromJson(j['provider_profile'] as Json),
    balancePaisa: _int(j['balance_paisa']),
    activeJobs: _int(j['active_jobs']),
    jobs: _list(j['jobs'], JobRow.fromJson),
    transactions: _list(j['transactions'], EntryRow.fromJson),
    reviews: _list(j['reviews_received'], ReviewRow.fromJson),
    actions: _list(j['actions'], AdminAction.fromJson),
  );

  final UserRow user;
  final ProviderProfileInfo? profile;
  final int balancePaisa;
  final int activeJobs;
  final List<JobRow> jobs;
  final List<EntryRow> transactions;
  final List<ReviewRow> reviews;
  final List<AdminAction> actions;
  final String checkReason;
  final DateTime? checkSubmittedAt;
  final List<AdminDocument> documents;

  /// The card details sent with the check.
  final CardInfo? card;

  /// What the approving admin confirmed.
  final List<String> checklist;

  /// What an admin must confirm to approve.
  final List<String> checkItems;

  /// Other accounts that gave the same citizenship number.
  final List<IdentityMatch> identityMatches;

  /// Other accounts that signed in on the same phone.
  final List<LinkedAccount> linkedAccounts;
  final List<WithdrawalRow> withdrawals;
  final Json? availability;

  /// flags_open, flags_total, disputes and cancellations.
  final Json risk;

  /// Raw flag rows; read them with FlagRow.fromJson.
  final List<Json> flags;

  final PoliceCheckInfo? police;
  final SelfieCheckInfo? selfie;

  /// What providers privately said about this person as a customer.
  final List<CustomerRatingRow> customerRatings;
}

/// A provider's police clearance report check.
class PoliceCheckInfo {
  const PoliceCheckInfo({
    required this.status,
    required this.reason,
    required this.issuedOn,
    this.submittedAt,
    this.validUntil,
  });

  factory PoliceCheckInfo.fromJson(Json j) => PoliceCheckInfo(
    status: _str(j['status']),
    reason: _str(j['reason']),
    issuedOn: _str(j['issued_on']),
    submittedAt: _date(j['submitted_at']),
    validUntil: _date(j['valid_until']),
  );

  /// PENDING, APPROVED or REJECTED for the latest report.
  final String status;
  final String reason;

  /// The date printed on the last approved report.
  final String issuedOn;
  final DateTime? submittedAt;

  /// The badge shows until then.
  final DateTime? validUntil;

  bool get valid => validUntil?.isAfter(DateTime.now()) ?? false;
}

/// The occasional fresh selfie asked of a verified provider.
class SelfieCheckInfo {
  const SelfieCheckInfo({
    required this.status,
    required this.reason,
    required this.paused,
    this.askedAt,
    this.dueBy,
    this.submittedAt,
    this.lastPassedAt,
  });

  factory SelfieCheckInfo.fromJson(Json j) => SelfieCheckInfo(
    status: _str(j['status']),
    reason: _str(j['reason']),
    paused: j['paused'] == true,
    askedAt: _date(j['asked_at']),
    dueBy: _date(j['due_by']),
    submittedAt: _date(j['submitted_at']),
    lastPassedAt: _date(j['last_passed_at']),
  );

  /// Empty, ASKED, PENDING or REJECTED.
  final String status;
  final String reason;

  /// The check took the Verified badge away.
  final bool paused;
  final DateTime? askedAt;
  final DateTime? dueBy;
  final DateTime? submittedAt;
  final DateTime? lastPassedAt;
}

/// A provider's private rating of this person as a customer.
class CustomerRatingRow {
  const CustomerRatingRow({
    required this.jobId,
    required this.provider,
    required this.rating,
    required this.tags,
    required this.note,
    required this.createdAt,
  });

  factory CustomerRatingRow.fromJson(Json j) => CustomerRatingRow(
    jobId: _str(j['job_id']),
    provider: Person.fromJson(j['provider'] as Json),
    rating: _int(j['rating']),
    tags: ((j['tags'] as List?) ?? const []).cast<String>(),
    note: _str(j['note']),
    createdAt: _date(j['created_at'])!,
  );

  final String jobId;
  final Person provider;
  final int rating;
  final List<String> tags;
  final String note;
  final DateTime createdAt;

  bool get problem => rating <= 2 || tags.isNotEmpty;
}

/// The problems a provider can report about a customer.
const customerProblemLabels = {
  'no_show': 'Not home at the agreed time',
  'different_job': 'Job was different from the post',
  'rude': 'Rude or abusive',
  'unsafe': 'Felt unsafe',
  'off_platform': 'Asked to pay outside the app',
};

class JobRow {
  const JobRow({
    required this.id,
    required this.status,
    required this.category,
    required this.description,
    required this.address,
    required this.seeker,
    required this.provider,
    required this.escrowPaisa,
    required this.bidCount,
    required this.disputed,
    required this.needsReview,
    required this.claimOpen,
    required this.createdAt,
  });

  factory JobRow.fromJson(Json j) => JobRow(
    id: _str(j['id']),
    status: _str(j['status']),
    category: _str(j['category']),
    description: _str(j['description']),
    address: _str(j['address']),
    seeker: Person.fromJson(j['seeker'] as Json?),
    provider: j['provider'] == null
        ? null
        : Person.fromJson(j['provider'] as Json),
    escrowPaisa: _int(j['escrow_amount_paisa']),
    bidCount: _int(j['bid_count']),
    disputed: j['disputed'] == true,
    needsReview: j['needs_review'] == true,
    claimOpen: j['claim_open'] == true,
    createdAt: _date(j['created_at'])!,
  );

  final String id;
  final String status;
  final String category;
  final String description;
  final String address;
  final Person seeker;
  final Person? provider;
  final int escrowPaisa;
  final int bidCount;
  final bool disputed;
  final bool needsReview;
  final bool claimOpen;
  final DateTime createdAt;

  /// Something an admin has to decide.
  bool get needsAction =>
      disputed || needsReview || claimOpen || status == 'MANUAL_FALLBACK';
}

class BidRow {
  const BidRow({
    required this.id,
    required this.provider,
    required this.amountPaisa,
    required this.status,
    required this.partsIncluded,
    required this.note,
    required this.createdAt,
  });

  factory BidRow.fromJson(Json j) => BidRow(
    id: _str(j['id']),
    provider: Person.fromJson(j['provider'] as Json?),
    amountPaisa: _int(j['amount_paisa']),
    status: _str(j['status']),
    partsIncluded: j['parts_included'] == true,
    note: _str(j['note']),
    createdAt: _date(j['created_at'])!,
  );

  final String id;
  final Person provider;
  final int amountPaisa;
  final String status;
  final bool partsIncluded;
  final String note;
  final DateTime createdAt;
}

/// A chat message as admins see it: with hidden contact details, earlier
/// edits and deleted content.
class MessageRow {
  const MessageRow({
    required this.id,
    required this.convId,
    required this.senderId,
    required this.kind,
    required this.body,
    required this.original,
    required this.fileId,
    required this.fileType,
    required this.durationMs,
    required this.lat,
    required this.lng,
    required this.callOutcome,
    required this.callSeconds,
    required this.history,
    required this.edited,
    required this.deleted,
    required this.createdAt,
  });

  factory MessageRow.fromJson(Json j) {
    final attachment = j['attachment'] as Json?;
    final location = j['location'] as Json?;
    final call = j['call'] as Json?;
    return MessageRow(
      id: _str(j['id']),
      convId: _str(j['conv_id']),
      senderId: _str(j['sender_id']),
      kind: j['kind'] == null || j['kind'] == '' ? 'text' : _str(j['kind']),
      body: _str(j['body']),
      original: _str(j['original']),
      fileId: attachment == null ? '' : _str(attachment['id']),
      fileType: attachment == null ? '' : _str(attachment['type']),
      durationMs: (attachment?['duration_ms'] as num?)?.toInt() ?? 0,
      lat: (location?['lat'] as num?)?.toDouble(),
      lng: (location?['lng'] as num?)?.toDouble(),
      callOutcome: call == null ? '' : _str(call['outcome']),
      callSeconds: (call?['duration_s'] as num?)?.toInt() ?? 0,
      history: _list(j['history'], MessageRevision.fromJson),
      edited: j['edited_at'] != null,
      deleted: j['deleted_at'] != null,
      createdAt: _date(j['created_at'])!,
    );
  }

  final String id;
  final String convId;
  final String senderId;
  final String kind;
  final String body;

  /// The text before contact details were hidden, if any were.
  final String original;
  final String fileId;
  final String fileType;
  final int durationMs;
  final double? lat;
  final double? lng;
  final String callOutcome;
  final int callSeconds;
  final List<MessageRevision> history;
  final bool edited;
  final bool deleted;
  final DateTime createdAt;
}

/// What a message said before it was edited or deleted.
class MessageRevision {
  const MessageRevision({
    required this.action,
    required this.body,
    required this.fileId,
    required this.fileType,
    required this.at,
  });

  factory MessageRevision.fromJson(Json j) {
    final attachment = j['attachment'] as Json?;
    return MessageRevision(
      action: _str(j['action']),
      body: _str(j['body']),
      fileId: attachment == null ? '' : _str(attachment['id']),
      fileType: attachment == null ? '' : _str(attachment['type']),
      at: _date(j['at'])!,
    );
  }

  final String action;
  final String body;
  final String fileId;
  final String fileType;
  final DateTime at;
}

/// One conversation on a job: the customer and one provider.
class ChatRow {
  const ChatRow({
    required this.id,
    required this.providerId,
    required this.providerName,
  });

  factory ChatRow.fromJson(Json j) {
    final provider = j['provider'] as Json? ?? const {};
    return ChatRow(
      id: _str(j['id']),
      providerId: _str(j['provider_id']),
      providerName: _str(provider['name']),
    );
  }

  final String id;
  final String providerId;
  final String providerName;
}

/// The parts of the raw job record that the detail page shows.
class JobRecord {
  const JobRecord({
    required this.raw,
    required this.serviceId,
    required this.preferredDate,
    required this.preferredSlot,
    required this.dispute,
    required this.cancellation,
    required this.claim,
    required this.resolution,
    required this.escrowReviewDueAt,
    required this.autoReleaseAt,
    required this.seekerConfirmedAt,
    required this.providerConfirmedAt,
    required this.photoCount,
    required this.lat,
    required this.lng,
  });

  factory JobRecord.fromJson(Json j) {
    final coords = (j['job_location'] as Json?)?['coordinates'] as List?;
    return JobRecord(
      raw: j,
      serviceId: _str(j['service_id']),
      preferredDate: _str(j['preferred_date']),
      preferredSlot: _str(j['preferred_slot']),
      dispute: j['dispute'] as Json?,
      cancellation: j['cancellation'] as Json?,
      claim: j['warranty_claim'] as Json?,
      resolution: j['escrow_resolution'] as Json?,
      escrowReviewDueAt: _date(j['escrow_review_due_at']),
      autoReleaseAt: _date(j['auto_release_at']),
      seekerConfirmedAt: _date(j['seeker_confirmed_at']),
      providerConfirmedAt: _date(j['provider_confirmed_at']),
      photoCount: ((j['photo_ids'] as List?) ?? const []).length,
      lng: coords == null ? null : _double(coords[0]),
      lat: coords == null ? null : _double(coords[1]),
    );
  }

  final Json raw;
  final String serviceId;
  final String preferredDate;
  final String preferredSlot;
  final Json? dispute;
  final Json? cancellation;
  final Json? claim;
  final Json? resolution;
  final DateTime? escrowReviewDueAt;
  final DateTime? autoReleaseAt;
  final DateTime? seekerConfirmedAt;
  final DateTime? providerConfirmedAt;
  final int photoCount;
  final double? lat;
  final double? lng;
}

class JobDetail {
  const JobDetail({
    required this.record,
    required this.summary,
    required this.bids,
    required this.chats,
    required this.messages,
    required this.ledger,
    required this.review,
    required this.actions,
  });

  factory JobDetail.fromJson(Json j) => JobDetail(
    record: JobRecord.fromJson(j['job'] as Json),
    summary: JobRow.fromJson(j['summary'] as Json),
    bids: _list(j['bids'], BidRow.fromJson),
    chats: _list(j['chats'], ChatRow.fromJson),
    messages: _list(j['messages'], MessageRow.fromJson),
    ledger: _list(j['ledger'], EntryRow.fromJson),
    review: j['review'] == null
        ? null
        : ReviewRow.fromJson(j['review'] as Json),
    actions: _list(j['actions'], AdminAction.fromJson),
  );

  final JobRecord record;
  final JobRow summary;
  final List<BidRow> bids;
  final List<ChatRow> chats;
  final List<MessageRow> messages;
  final List<EntryRow> ledger;
  final ReviewRow? review;
  final List<AdminAction> actions;
}

class EntryRow {
  const EntryRow({
    required this.id,
    required this.group,
    required this.account,
    required this.userId,
    required this.userName,
    required this.amountPaisa,
    required this.type,
    required this.jobId,
    required this.createdAt,
  });

  factory EntryRow.fromJson(Json j) => EntryRow(
    id: _str(j['id']),
    group: _str(j['group']),
    account: _str(j['account']),
    userId: _str(j['user_id']),
    userName: _str(j['user_name']),
    amountPaisa: _int(j['amount_paisa']),
    type: _str(j['type']),
    jobId: _str(j['job_id']),
    createdAt: _date(j['created_at'])!,
  );

  final String id;
  final String group;
  final String account;
  final String userId;
  final String userName;
  final int amountPaisa;
  final String type;
  final String jobId;
  final DateTime createdAt;

  /// "Wallet", "Job escrow", "Commission" or "Payment gateway".
  String get accountLabel {
    if (account.startsWith('user:')) {
      return userName.isNotEmpty ? '$userName (wallet)' : 'Wallet';
    }
    if (account.startsWith('escrow:')) return 'Job escrow';
    if (account == 'system:commission') return 'Commission';
    if (account.startsWith('external:')) return 'Payment gateway';
    return account;
  }
}

class Money {
  const Money({
    required this.commissionPaisa,
    required this.escrowHeldPaisa,
    required this.walletsPaisa,
    required this.withdrawalsWaitingPaisa,
    required this.toppedUpPaisa,
    required this.booksBalancePaisa,
    required this.mismatched,
    required this.unbalanced,
    required this.healthy,
  });

  factory Money.fromJson(Json j) => Money(
    commissionPaisa: _int(j['commission_paisa']),
    escrowHeldPaisa: _int(j['escrow_held_paisa']),
    walletsPaisa: _int(j['wallets_paisa']),
    withdrawalsWaitingPaisa: _int(j['withdrawals_waiting_paisa']),
    toppedUpPaisa: _int(j['topped_up_paisa']),
    booksBalancePaisa: _int(j['books_balance_paisa']),
    mismatched: ((j['mismatched_accounts'] as List?) ?? const [])
        .cast<String>(),
    unbalanced: ((j['unbalanced_postings'] as List?) ?? const [])
        .cast<String>(),
    healthy: j['healthy'] == true,
  );

  final int commissionPaisa;
  final int escrowHeldPaisa;
  final int walletsPaisa;
  final int withdrawalsWaitingPaisa;
  final int toppedUpPaisa;
  final int booksBalancePaisa;
  final List<String> mismatched;
  final List<String> unbalanced;
  final bool healthy;
}

class Day {
  const Day({
    required this.date,
    required this.posted,
    required this.completed,
    required this.cancelled,
    required this.newUsers,
    required this.gmvPaisa,
    required this.commissionPaisa,
    required this.payoutsPaisa,
    required this.refundsPaisa,
    required this.topUpsPaisa,
    required this.withdrawalsPaisa,
  });

  factory Day.fromJson(Json j) => Day(
    withdrawalsPaisa: _int(j['withdrawals_paisa']),
    date: _str(j['date']),
    posted: _int(j['jobs_posted']),
    completed: _int(j['jobs_completed']),
    cancelled: _int(j['jobs_cancelled']),
    newUsers: _int(j['new_users']),
    gmvPaisa: _int(j['gmv_paisa']),
    commissionPaisa: _int(j['commission_paisa']),
    payoutsPaisa: _int(j['payouts_paisa']),
    refundsPaisa: _int(j['refunds_paisa']),
    topUpsPaisa: _int(j['top_ups_paisa']),
  );

  final String date;
  final int posted;
  final int completed;
  final int cancelled;
  final int newUsers;
  final int gmvPaisa;
  final int commissionPaisa;
  final int payoutsPaisa;
  final int refundsPaisa;
  final int topUpsPaisa;
  final int withdrawalsPaisa;
}

class Overview {
  const Overview({
    required this.users,
    required this.providers,
    required this.verifiedProviders,
    required this.suspended,
    required this.newThisWeek,
    required this.jobsByStatus,
    required this.disputes,
    required this.cancellationReviews,
    required this.guaranteeClaims,
    required this.unmatched,
    required this.unverifiedProviders,
    required this.identityChecks,
    required this.withdrawals,
    this.policeChecks = 0,
    this.selfieChecks = 0,
    required this.support,
    required this.flags,
    required this.money,
    this.sos = 0,
    this.oldestCheckSince,
    required this.last30,
    required this.days,
  });

  factory Overview.fromJson(Json j) {
    final u = j['users'] as Json;
    final a = j['attention'] as Json;
    return Overview(
      users: _int(u['total']),
      providers: _int(u['providers']),
      verifiedProviders: _int(u['verified_providers']),
      suspended: _int(u['suspended']),
      newThisWeek: _int(u['new_this_week']),
      jobsByStatus: {
        for (final e in ((j['jobs_by_status'] as Json?) ?? const {}).entries)
          e.key: _int(e.value),
      },
      disputes: _int(a['disputes']),
      cancellationReviews: _int(a['cancellation_reviews']),
      guaranteeClaims: _int(a['guarantee_claims']),
      unmatched: _int(a['unmatched_jobs']),
      unverifiedProviders: _int(a['unverified_providers']),
      identityChecks: _int(a['identity_checks']),
      policeChecks: _int(a['police_checks']),
      selfieChecks: _int(a['selfie_checks']),
      oldestCheckSince: _date(a['oldest_check_since']),
      sos: _int(a['sos']),
      withdrawals: _int(a['withdrawals']),
      support: _int(a['support']),
      flags: _int(a['flags']),
      money: Money.fromJson(j['money'] as Json),
      last30: Day.fromJson(j['last_30_days'] as Json),
      days: _list(j['days'], Day.fromJson),
    );
  }

  final int users;
  final int providers;
  final int verifiedProviders;
  final int suspended;
  final int newThisWeek;
  final Map<String, int> jobsByStatus;
  final int disputes;
  final int cancellationReviews;
  final int guaranteeClaims;
  final int unmatched;
  final int unverifiedProviders;
  final int identityChecks;

  /// Police reports and fresh selfies waiting for a decision.
  final int policeChecks;
  final int selfieChecks;

  /// When the longest-waiting identity check was sent.
  final DateTime? oldestCheckSince;

  /// Help requests from jobs that no admin has reviewed yet.
  final int sos;
  final int withdrawals;
  final int support;
  final int flags;
  final Money money;
  final Day last30;
  final List<Day> days;

  int get needsAction =>
      disputes +
      cancellationReviews +
      guaranteeClaims +
      unmatched +
      identityChecks +
      policeChecks +
      selfieChecks +
      withdrawals +
      support +
      flags;

  int status(String s) => jobsByStatus[s] ?? 0;
}

class CategoryRow {
  const CategoryRow({
    required this.id,
    required this.name,
    required this.posted,
    required this.completed,
    required this.cancelled,
    required this.valuePaisa,
  });

  factory CategoryRow.fromJson(Json j) => CategoryRow(
    id: _int(j['category_id']),
    name: _str(j['name']),
    posted: _int(j['jobs_posted']),
    completed: _int(j['jobs_completed']),
    cancelled: _int(j['jobs_cancelled']),
    valuePaisa: _int(j['completed_value_paisa']),
  );

  final int id;
  final String name;
  final int posted;
  final int completed;
  final int cancelled;
  final int valuePaisa;
}

class ProviderRow {
  const ProviderRow({
    required this.person,
    required this.completed,
    required this.valuePaisa,
    required this.rating,
    required this.verified,
  });

  factory ProviderRow.fromJson(Json j) => ProviderRow(
    person: Person.fromJson(j),
    completed: _int(j['jobs_completed']),
    valuePaisa: _int(j['completed_value_paisa']),
    rating: _double(j['rating']),
    verified: j['verified'] == true,
  );

  final Person person;
  final int completed;
  final int valuePaisa;
  final double rating;
  final bool verified;
}

class Report {
  const Report({
    required this.from,
    required this.to,
    required this.totals,
    required this.days,
    required this.categories,
    required this.topProviders,
  });

  factory Report.fromJson(Json j) => Report(
    from: _str(j['from']),
    to: _str(j['to']),
    totals: Day.fromJson(j['totals'] as Json),
    days: _list(j['days'], Day.fromJson),
    categories: _list(j['categories'], CategoryRow.fromJson),
    topProviders: _list(j['top_providers'], ProviderRow.fromJson),
  );

  final String from;
  final String to;
  final Day totals;
  final List<Day> days;
  final List<CategoryRow> categories;
  final List<ProviderRow> topProviders;
}

class AdminAction {
  const AdminAction({
    required this.id,
    required this.adminId,
    required this.adminName,
    required this.action,
    required this.targetType,
    required this.targetId,
    required this.detail,
    required this.at,
  });

  factory AdminAction.fromJson(Json j) => AdminAction(
    id: _str(j['id']),
    adminId: _str(j['admin_id']),
    adminName: _str(j['admin_name']),
    action: _str(j['action']),
    targetType: _str(j['target_type']),
    targetId: _str(j['target_id']),
    detail: _str(j['detail']),
    at: _date(j['at'])!,
  );

  final String id;
  final String adminId;
  final String adminName;
  final String action;
  final String targetType;
  final String targetId;
  final String detail;
  final DateTime at;

  String get label => switch (action) {
    'user.suspend' => 'Suspended an account',
    'user.unsuspend' => 'Lifted a suspension',
    'provider.verify' => 'Verified a provider',
    'provider.unverify' => 'Removed verification',
    'job.resolve_escrow' => 'Decided a payment',
    'job.close_claim' => 'Closed a guarantee claim',
    'provider.check_approve' => 'Approved an identity check',
    'provider.check_reject' => 'Rejected an identity check',
    'withdrawal.paid' => 'Sent a withdrawal',
    'withdrawal.refused' => 'Refused a withdrawal',
    'support.close' => 'Closed a support conversation',
    'flag.review' => 'Reviewed a flag',
    'catalog.service' => 'Changed a service',
    'catalog.category' => 'Changed a category',
    'settings.save' => 'Changed the helpline',
    _ => action,
  };
}

class AdminDocument {
  const AdminDocument({
    required this.id,
    required this.kind,
    required this.label,
    required this.type,
    required this.createdAt,
  });

  factory AdminDocument.fromJson(Json j) => AdminDocument(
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

  String get title => switch (kind) {
    'citizenship_front' => 'Citizenship card, front',
    'citizenship_back' => 'Citizenship card, back',
    'selfie_with_card' => 'Selfie holding the card',
    'police_clearance' => 'Police clearance report',
    'selfie_check' => 'Fresh selfie',
    _ => label.isEmpty ? 'Certificate' : 'Certificate: $label',
  };

  /// Card sides and the selfie come first, in the order admins compare them.
  int get order => switch (kind) {
    'citizenship_front' => 0,
    'selfie_with_card' => 1,
    'citizenship_back' => 2,
    'police_clearance' => 3,
    _ => 4,
  };
}

/// What a provider typed from their citizenship card.
class CardInfo {
  const CardInfo({
    required this.fullName,
    required this.number,
    required this.dateOfBirth,
    required this.district,
  });

  static CardInfo? fromJson(Json? j) => j == null
      ? null
      : CardInfo(
          fullName: _str(j['full_name']),
          number: _str(j['citizenship_number']),
          dateOfBirth: _str(j['date_of_birth']),
          district: _str(j['district']),
        );

  final String fullName;
  final String number;
  final String dateOfBirth;
  final String district;
}

/// Another account that gave the same citizenship number.
class IdentityMatch {
  const IdentityMatch({
    required this.id,
    required this.name,
    required this.phone,
    required this.status,
  });

  factory IdentityMatch.fromJson(Json j) => IdentityMatch(
    id: _str(j['id']),
    name: _str(j['name']),
    phone: _str(j['phone']),
    status: _str(j['check_status']),
  );

  final String id;
  final String name;
  final String phone;
  final String status;
}

/// Another account that signed in on the same phone.
class LinkedAccount {
  const LinkedAccount({
    required this.id,
    required this.name,
    required this.phone,
    required this.suspended,
    this.lastSeen,
  });

  factory LinkedAccount.fromJson(Json j) => LinkedAccount(
    id: _str(j['id']),
    name: _str(j['name']),
    phone: _str(j['phone']),
    suspended: j['suspended'] == true,
    lastSeen: DateTime.tryParse(_str(j['last_seen'])),
  );

  final String id;
  final String name;
  final String phone;
  final bool suspended;
  final DateTime? lastSeen;
}

class WithdrawalRow {
  const WithdrawalRow({
    required this.id,
    required this.userId,
    required this.person,
    required this.verified,
    required this.amountPaisa,
    required this.method,
    required this.bankName,
    required this.accountName,
    required this.accountNumber,
    required this.walletId,
    required this.status,
    required this.reference,
    required this.reason,
    required this.createdAt,
    required this.decidedAt,
  });

  factory WithdrawalRow.fromJson(Json j) {
    final d = (j['destination'] as Json?) ?? const {};
    return WithdrawalRow(
      id: _str(j['id']),
      userId: _str(j['user_id']),
      person: Person.fromJson(j['person'] as Json?),
      verified: j['verified'] == true,
      amountPaisa: _int(j['amount_paisa']),
      method: _str(d['method']),
      bankName: _str(d['bank_name']),
      accountName: _str(d['account_name']),
      accountNumber: _str(d['account_number']),
      walletId: _str(d['wallet_id']),
      status: _str(j['status']),
      reference: _str(j['reference']),
      reason: _str(j['reason']),
      createdAt: _date(j['created_at'])!,
      decidedAt: _date(j['decided_at']),
    );
  }

  final String id;
  final String userId;
  final Person person;
  final bool verified;
  final int amountPaisa;
  final String method;
  final String bankName;
  final String accountName;
  final String accountNumber;
  final String walletId;
  final String status;
  final String reference;
  final String reason;
  final DateTime createdAt;
  final DateTime? decidedAt;

  /// Everything an admin needs to make the transfer.
  String get sendTo => switch (method) {
    'esewa' => 'eSewa $walletId, $accountName',
    'khalti' => 'Khalti $walletId, $accountName',
    _ => '$bankName, account $accountNumber, $accountName',
  };
}
