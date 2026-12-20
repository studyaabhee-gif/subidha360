import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/providers/core_providers.dart';
import '../domain/bid.dart';
import '../domain/customer_rating.dart';
import '../domain/job.dart';
import '../domain/past_work.dart';
import '../domain/sos.dart';
import '../domain/provider_profile.dart';
import '../domain/receipt.dart';
import '../domain/repeat_plan.dart';

part 'job_repository.g.dart';

@Riverpod(keepAlive: true)
JobRepository jobRepository(Ref ref) => JobRepository(ref.watch(dioProvider));

class JobRepository {
  const JobRepository(this._dio);

  final Dio _dio;

  Future<List<Job>> _list(String path) => apiCall(() async {
    final response = await _dio.get<List<dynamic>>(path);
    return response.data!
        .map((row) => Job.fromJson(row as Map<String, dynamic>))
        .toList();
  });

  Future<Job> _action(String path, [Map<String, dynamic>? body]) => apiCall(
    () async {
      final response = await _dio.post<Map<String, dynamic>>(path, data: body);
      return Job.fromJson(response.data!);
    },
  );

  Future<List<Job>> myJobs() => _list('/v1/jobs');

  Future<List<Job>> feed() => _list('/v1/jobs/feed');

  Future<List<Job>> assigned() => _list('/v1/jobs/assigned');

  /// The provider's booked jobs from today on, as-soon-as-possible jobs first.
  Future<List<Job>> calendar() => _list('/v1/me/calendar');

  Future<Job> job(String id) => apiCall(() async {
    final response = await _dio.get<Map<String, dynamic>>('/v1/jobs/$id');
    return Job.fromJson(response.data!);
  });

  Future<Receipt> receipt(String id) => apiCall(() async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/v1/jobs/$id/receipt',
    );
    return Receipt.fromJson(response.data!);
  });

  Future<Job> create({
    required int categoryId,
    required String description,
    required String address,
    required double lat,
    required double lng,
    String? serviceId,
    String? preferredDate,
    String? preferredSlot,
    String? preferredProviderId,
    bool bookNow = false,
  }) => _action('/v1/jobs', {
    if (bookNow) 'book_now': true,
    'category_id': categoryId,
    'description': description,
    'address': address,
    'lat': lat,
    'lng': lng,
    'service_id': ?serviceId,
    'preferred_date': ?preferredDate,
    'preferred_slot': ?preferredSlot,
    'preferred_provider_id': ?preferredProviderId,
  });

  Future<void> uploadPhoto(String jobId, Uint8List bytes) => apiCall(() async {
    await _dio.post<void>(
      '/v1/jobs/$jobId/photos',
      data: bytes,
      options: Options(contentType: 'application/octet-stream'),
    );
  });

  Future<Uint8List> photo(String jobId, String photoId) => apiCall(() async {
    final response = await _dio.get<List<int>>(
      '/v1/jobs/$jobId/photos/$photoId',
      options: Options(responseType: ResponseType.bytes),
    );
    return Uint8List.fromList(response.data!);
  });

  Future<void> deletePhoto(String jobId, String photoId) => apiCall(() async {
    await _dio.delete<void>('/v1/jobs/$jobId/photos/$photoId');
  });

  /// Sends a clip of the problem. [onProgress] gets the share sent, 0 to 1.
  Future<void> uploadVideo(
    String jobId,
    Uint8List bytes, {
    void Function(double sent)? onProgress,
  }) => apiCall(() async {
    await _dio.post<void>(
      '/v1/jobs/$jobId/videos',
      data: bytes,
      options: Options(
        contentType: 'application/octet-stream',
        // A clip can take a while on mobile data.
        sendTimeout: const Duration(minutes: 5),
      ),
      onSendProgress: onProgress == null
          ? null
          : (sent, total) => onProgress(total > 0 ? sent / total : 0),
    );
  });

  /// A short-lived address a video player can stream from without logging in.
  Future<Uri> videoLink(String jobId, String videoId) => apiCall(() async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/v1/jobs/$jobId/videos/$videoId/link',
    );
    return Uri.parse(_dio.options.baseUrl)
        .resolve(response.data!['url'] as String);
  });

  Future<void> deleteVideo(String jobId, String videoId) => apiCall(() async {
    await _dio.delete<void>('/v1/jobs/$jobId/videos/$videoId');
  });

  /// A null date means as soon as possible.
  Future<Job> reschedule(String id, {String? date, String? slot}) => _action(
    '/v1/jobs/$id/reschedule',
    {'preferred_date': date ?? '', 'preferred_slot': slot ?? ''},
  );

  Future<void> shareLocation(String id, double lat, double lng) =>
      apiCall(() async {
        await _dio.put<void>(
          '/v1/jobs/$id/tracking',
          data: {'lat': lat, 'lng': lng},
        );
      });

  Future<void> stopSharing(String id) => apiCall(() async {
    await _dio.delete<void>('/v1/jobs/$id/tracking');
  });

  /// Null when the provider isn't sharing their position.
  Future<LiveLocation?> tracking(String id) => apiCall(() async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/v1/jobs/$id/tracking',
    );
    final body = response.data!;
    if (body['active'] != true) return null;
    return LiveLocation(
      lat: (body['lat'] as num).toDouble(),
      lng: (body['lng'] as num).toDouble(),
    );
  });

  Future<List<PublicProfile>> favorites() => apiCall(() async {
    final response = await _dio.get<List<dynamic>>('/v1/me/favorites');
    return response.data!
        .map((row) => PublicProfile.fromJson(row as Map<String, dynamic>))
        .toList();
  });

  /// Per provider, the customer's finished jobs with them.
  Future<List<PastWork>> pastWork() => apiCall(() async {
    final response = await _dio.get<List<dynamic>>('/v1/me/past-work');
    return response.data!
        .map((row) => PastWork.fromJson(row as Map<String, dynamic>))
        .toList();
  });

  Future<void> addFavorite(String providerId) => apiCall(() async {
    await _dio.put<void>('/v1/me/favorites/$providerId');
  });

  Future<void> removeFavorite(String providerId) => apiCall(() async {
    await _dio.delete<void>('/v1/me/favorites/$providerId');
  });

  /// Whether each saved provider is free, busy or away, keyed by provider.
  Future<Map<String, SavedStatus>> savedStatuses() => apiCall(() async {
    final response = await _dio.get<List<dynamic>>('/v1/me/favorites/status');
    return {
      for (final row in response.data!)
        (row as Map<String, dynamic>)['provider_id'] as String:
            SavedStatus.fromJson(row),
    };
  });

  /// Asks to be told once when a saved provider is next free.
  Future<void> watchProvider(String providerId) => apiCall(() async {
    await _dio.put<void>('/v1/me/favorites/$providerId/watch');
  });

  Future<void> unwatchProvider(String providerId) => apiCall(() async {
    await _dio.delete<void>('/v1/me/favorites/$providerId/watch');
  });

  /// The regular booking started from this job, or null if there is none.
  Future<RepeatPlan?> repeatFromJob(String jobId) async {
    try {
      return await apiCall(() async {
        final response = await _dio.get<Map<String, dynamic>>(
          '/v1/jobs/$jobId/repeat',
        );
        return RepeatPlan.fromJson(response.data!);
      });
    } on ApiException catch (e) {
      if (e.status == 404) return null;
      rethrow;
    }
  }

  /// Starts a regular booking from a finished job.
  Future<RepeatPlan> createRepeat(
    String jobId, {
    required RepeatEvery every,
    required String firstDate,
    required String slot,
  }) => apiCall(() async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/v1/jobs/$jobId/repeat',
      data: {'every': every.wire, 'first_date': firstDate, 'slot': slot},
    );
    return RepeatPlan.fromJson(response.data!);
  });

  Future<List<RepeatPlan>> repeats() => apiCall(() async {
    final response = await _dio.get<List<dynamic>>('/v1/me/repeats');
    return response.data!
        .map((row) => RepeatPlan.fromJson(row as Map<String, dynamic>))
        .toList();
  });

  Future<RepeatPlan> pauseRepeat(String id, {required bool paused}) =>
      apiCall(() async {
        final response = await _dio.patch<Map<String, dynamic>>(
          '/v1/me/repeats/$id',
          data: {'paused': paused},
        );
        return RepeatPlan.fromJson(response.data!);
      });

  /// Moves the next visit on by one step.
  Future<RepeatPlan> skipRepeat(String id) => apiCall(() async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/v1/me/repeats/$id/skip',
    );
    return RepeatPlan.fromJson(response.data!);
  });

  Future<void> deleteRepeat(String id) => apiCall(() async {
    await _dio.delete<void>('/v1/me/repeats/$id');
  });

  Future<List<Bid>> bids(String jobId) => apiCall(() async {
    final response = await _dio.get<List<dynamic>>('/v1/jobs/$jobId/bids');
    return response.data!
        .map((row) => Bid.fromJson(row as Map<String, dynamic>))
        .toList();
  });

  Future<void> placeBid(String jobId, BidDraft draft) => apiCall(() async {
    await _dio.post<void>(
      '/v1/jobs/$jobId/bids',
      data: {
        'amount_paisa': draft.amountPaisa,
        'parts_included': draft.partsIncluded,
        'note': draft.note,
      },
    );
  });

  Future<void> acceptBid(String jobId, String bidId) => apiCall(() async {
    await _dio.post<void>('/v1/jobs/$jobId/bids/$bidId/accept');
  });

  Future<Job> take(String id) => _action('/v1/jobs/$id/take');

  /// Starts work. [code] is the customer's 4-digit start code.
  Future<Job> start(String id, String code) =>
      _action('/v1/jobs/$id/start', {'code': code});

  /// The customer's start code for a hired job; [fresh] makes a new one.
  Future<String> startCode(String id, {bool fresh = false}) =>
      apiCall(() async {
        final path = '/v1/jobs/$id/start-code';
        final response = fresh
            ? await _dio.post<Map<String, dynamic>>(path)
            : await _dio.get<Map<String, dynamic>>(path);
        return response.data!['code'] as String;
      });

  /// Asks for urgent help during a job. Returns who was alerted.
  Future<SosResult> sos(String id, {double? lat, double? lng}) =>
      apiCall(() async {
        final response = await _dio.post<Map<String, dynamic>>(
          '/v1/jobs/$id/sos',
          data: lat == null || lng == null ? null : {'lat': lat, 'lng': lng},
        );
        return SosResult.fromJson(response.data!);
      });

  Future<Job> confirm(String id) => _action('/v1/jobs/$id/confirm');

  Future<Job> cancel(String id, String reason) =>
      _action('/v1/jobs/$id/cancel', {'reason': reason});

  Future<Job> dispute(String id, String reason) =>
      _action('/v1/jobs/$id/dispute', {'reason': reason});

  Future<Job> claimWarranty(String id, String reason) =>
      _action('/v1/jobs/$id/warranty-claim', {'reason': reason});

  Future<void> review(
    String id, {
    required int rating,
    required List<String> tags,
    required String comment,
  }) => apiCall(() async {
    await _dio.post<void>(
      '/v1/jobs/$id/review',
      data: {'rating': rating, 'tags': tags, 'comment': comment},
    );
  });

  /// The rating this provider gave the customer on a job, or null if none.
  Future<CustomerRating?> customerRating(String id) async {
    try {
      return await apiCall(() async {
        final response = await _dio.get<Map<String, dynamic>>(
          '/v1/jobs/$id/customer-rating',
        );
        return CustomerRating.fromJson(response.data!);
      });
    } on ApiException catch (e) {
      if (e.status == 404) return null;
      rethrow;
    }
  }

  /// Rates the customer privately, once per job.
  Future<void> rateCustomer(String id, CustomerRating rating) =>
      apiCall(() async {
        await _dio.post<void>(
          '/v1/jobs/$id/customer-rating',
          data: rating.toJson(),
        );
      });

  Future<(PublicProfile, List<Review>)> provider(String id) =>
      apiCall(() async {
        final response = await _dio.get<Map<String, dynamic>>(
          '/v1/providers/$id',
        );
        final body = response.data!;
        return (
          PublicProfile.fromJson(body['profile'] as Map<String, dynamic>),
          (body['reviews'] as List<dynamic>)
              .map((row) => Review.fromJson(row as Map<String, dynamic>))
              .toList(),
        );
      });
}
