/// The finished jobs a customer had done by one provider, so they can book
/// that provider again for the same thing.
class PastWork {
  const PastWork({
    required this.providerId,
    required this.lastJobId,
    required this.categoryId,
    required this.completedAt,
    this.serviceId = '',
    this.jobs = 1,
  });

  factory PastWork.fromJson(Map<String, dynamic> json) => PastWork(
    providerId: json['provider_id'] as String,
    lastJobId: json['last_job_id'] as String,
    categoryId: (json['category_id'] as num?)?.toInt() ?? 0,
    serviceId: json['service_id'] as String? ?? '',
    completedAt:
        DateTime.tryParse(json['completed_at'] as String? ?? '')?.toLocal() ??
        DateTime.now(),
    jobs: (json['jobs'] as num?)?.toInt() ?? 1,
  );

  final String providerId;

  /// The most recent finished job, copied when booking again.
  final String lastJobId;
  final int categoryId;
  final String serviceId;
  final DateTime completedAt;
  final int jobs;
}
