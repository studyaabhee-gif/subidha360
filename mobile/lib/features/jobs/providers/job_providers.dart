import 'dart:typed_data';

import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/realtime/realtime.dart';
import '../data/job_repository.dart';
import '../domain/bid.dart';
import '../domain/customer_rating.dart';
import '../domain/job.dart';
import '../domain/past_work.dart';
import '../domain/provider_profile.dart';
import '../domain/repeat_plan.dart';

part 'job_providers.g.dart';

// Job lists and screens reload by themselves when the server says one of
// the person's jobs changed: a new bid, a job nearby, work started.

@riverpod
Future<List<Job>> myJobs(Ref ref) {
  reloadOnLive(ref, (e) => isNotice(e, aboutAJob: true));
  return ref.watch(jobRepositoryProvider).myJobs();
}

@riverpod
Future<List<Job>> jobFeed(Ref ref) {
  reloadOnLive(
    ref,
    (e) => e.type == 'job.closed' || isNotice(e, aboutAJob: true),
  );
  return ref.watch(jobRepositoryProvider).feed();
}

@riverpod
Future<List<Job>> assignedJobs(Ref ref) {
  reloadOnLive(ref, (e) => isNotice(e, aboutAJob: true));
  return ref.watch(jobRepositoryProvider).assigned();
}

/// The provider's booked jobs from today on, for their calendar.
@riverpod
Future<List<Job>> calendar(Ref ref) {
  reloadOnLive(ref, (e) => isNotice(e, aboutAJob: true));
  return ref.watch(jobRepositoryProvider).calendar();
}

@riverpod
Future<Job> jobDetail(Ref ref, String id) {
  reloadOnLive(
    ref,
    (e) =>
        isNotice(e, jobId: id) ||
        (e.type == 'job.closed' && e.data['job_id'] == id),
  );
  return ref.watch(jobRepositoryProvider).job(id);
}

@riverpod
Future<List<Bid>> jobBids(Ref ref, String jobId) {
  reloadOnLive(ref, (e) => isNotice(e, jobId: jobId));
  return ref.watch(jobRepositoryProvider).bids(jobId);
}

@riverpod
Future<Uint8List> jobPhoto(Ref ref, String jobId, String photoId) =>
    ref.watch(jobRepositoryProvider).photo(jobId, photoId);

@riverpod
Future<List<PublicProfile>> favorites(Ref ref) =>
    ref.watch(jobRepositoryProvider).favorites();

/// Past work keyed by provider id.
@riverpod
Future<Map<String, PastWork>> pastWork(Ref ref) async {
  final rows = await ref.watch(jobRepositoryProvider).pastWork();
  return {for (final row in rows) row.providerId: row};
}

/// Whether each saved provider is free right now, keyed by provider id. It
/// reloads when the customer is told one is free.
@riverpod
Future<Map<String, SavedStatus>> savedStatuses(Ref ref) {
  reloadOnLive(ref, (e) => isNotice(e) && e.data['type'] == 'provider.free');
  return ref.watch(jobRepositoryProvider).savedStatuses();
}

/// The customer's regular bookings, soonest visit first.
@riverpod
Future<List<RepeatPlan>> repeats(Ref ref) {
  reloadOnLive(
    ref,
    (e) => isNotice(e) && '${e.data['type']}'.startsWith('repeat.'),
  );
  return ref.watch(jobRepositoryProvider).repeats();
}

/// The regular booking started from a job, if there is one.
@riverpod
Future<RepeatPlan?> jobRepeat(Ref ref, String jobId) =>
    ref.watch(jobRepositoryProvider).repeatFromJob(jobId);

@riverpod
Future<(PublicProfile, List<Review>)> providerDetail(Ref ref, String id) =>
    ref.watch(jobRepositoryProvider).provider(id);

/// What the job's provider privately said about the customer, if anything.
@riverpod
Future<CustomerRating?> customerRating(Ref ref, String jobId) =>
    ref.watch(jobRepositoryProvider).customerRating(jobId);
