// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'job_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(myJobs)
final myJobsProvider = MyJobsProvider._();

final class MyJobsProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<Job>>,
          List<Job>,
          FutureOr<List<Job>>
        >
    with $FutureModifier<List<Job>>, $FutureProvider<List<Job>> {
  MyJobsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'myJobsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$myJobsHash();

  @$internal
  @override
  $FutureProviderElement<List<Job>> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<List<Job>> create(Ref ref) {
    return myJobs(ref);
  }
}

String _$myJobsHash() => r'cab3e654180451b287a43a2da52c441698e17d84';

@ProviderFor(jobFeed)
final jobFeedProvider = JobFeedProvider._();

final class JobFeedProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<Job>>,
          List<Job>,
          FutureOr<List<Job>>
        >
    with $FutureModifier<List<Job>>, $FutureProvider<List<Job>> {
  JobFeedProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'jobFeedProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$jobFeedHash();

  @$internal
  @override
  $FutureProviderElement<List<Job>> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<List<Job>> create(Ref ref) {
    return jobFeed(ref);
  }
}

String _$jobFeedHash() => r'06192bc3657b884d9136d7136ff252efdb79eaca';

@ProviderFor(assignedJobs)
final assignedJobsProvider = AssignedJobsProvider._();

final class AssignedJobsProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<Job>>,
          List<Job>,
          FutureOr<List<Job>>
        >
    with $FutureModifier<List<Job>>, $FutureProvider<List<Job>> {
  AssignedJobsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'assignedJobsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$assignedJobsHash();

  @$internal
  @override
  $FutureProviderElement<List<Job>> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<List<Job>> create(Ref ref) {
    return assignedJobs(ref);
  }
}

String _$assignedJobsHash() => r'58be8e9838401a17c975dc7fad494d112d846af0';

/// The provider's booked jobs from today on, for their calendar.

@ProviderFor(calendar)
final calendarProvider = CalendarProvider._();

/// The provider's booked jobs from today on, for their calendar.

final class CalendarProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<Job>>,
          List<Job>,
          FutureOr<List<Job>>
        >
    with $FutureModifier<List<Job>>, $FutureProvider<List<Job>> {
  /// The provider's booked jobs from today on, for their calendar.
  CalendarProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'calendarProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$calendarHash();

  @$internal
  @override
  $FutureProviderElement<List<Job>> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<List<Job>> create(Ref ref) {
    return calendar(ref);
  }
}

String _$calendarHash() => r'5e7721c2596d5361c93ca169375213ba59a51e3a';

@ProviderFor(jobDetail)
final jobDetailProvider = JobDetailFamily._();

final class JobDetailProvider
    extends $FunctionalProvider<AsyncValue<Job>, Job, FutureOr<Job>>
    with $FutureModifier<Job>, $FutureProvider<Job> {
  JobDetailProvider._({
    required JobDetailFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'jobDetailProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$jobDetailHash();

  @override
  String toString() {
    return r'jobDetailProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<Job> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<Job> create(Ref ref) {
    final argument = this.argument as String;
    return jobDetail(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is JobDetailProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$jobDetailHash() => r'1e2be0c746e99a4ec6a04a23416e6b60e8df69ae';

final class JobDetailFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<Job>, String> {
  JobDetailFamily._()
    : super(
        retry: null,
        name: r'jobDetailProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  JobDetailProvider call(String id) =>
      JobDetailProvider._(argument: id, from: this);

  @override
  String toString() => r'jobDetailProvider';
}

@ProviderFor(jobBids)
final jobBidsProvider = JobBidsFamily._();

final class JobBidsProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<Bid>>,
          List<Bid>,
          FutureOr<List<Bid>>
        >
    with $FutureModifier<List<Bid>>, $FutureProvider<List<Bid>> {
  JobBidsProvider._({
    required JobBidsFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'jobBidsProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$jobBidsHash();

  @override
  String toString() {
    return r'jobBidsProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<List<Bid>> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<List<Bid>> create(Ref ref) {
    final argument = this.argument as String;
    return jobBids(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is JobBidsProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$jobBidsHash() => r'7de7ecc4aa24bff9e5f8d684001395d8cea61839';

final class JobBidsFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<List<Bid>>, String> {
  JobBidsFamily._()
    : super(
        retry: null,
        name: r'jobBidsProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  JobBidsProvider call(String jobId) =>
      JobBidsProvider._(argument: jobId, from: this);

  @override
  String toString() => r'jobBidsProvider';
}

@ProviderFor(jobPhoto)
final jobPhotoProvider = JobPhotoFamily._();

final class JobPhotoProvider
    extends
        $FunctionalProvider<
          AsyncValue<Uint8List>,
          Uint8List,
          FutureOr<Uint8List>
        >
    with $FutureModifier<Uint8List>, $FutureProvider<Uint8List> {
  JobPhotoProvider._({
    required JobPhotoFamily super.from,
    required (String, String) super.argument,
  }) : super(
         retry: null,
         name: r'jobPhotoProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$jobPhotoHash();

  @override
  String toString() {
    return r'jobPhotoProvider'
        ''
        '$argument';
  }

  @$internal
  @override
  $FutureProviderElement<Uint8List> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<Uint8List> create(Ref ref) {
    final argument = this.argument as (String, String);
    return jobPhoto(ref, argument.$1, argument.$2);
  }

  @override
  bool operator ==(Object other) {
    return other is JobPhotoProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$jobPhotoHash() => r'ce2364f198dd9b27b431a24ae0566f0ba324fa12';

final class JobPhotoFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<Uint8List>, (String, String)> {
  JobPhotoFamily._()
    : super(
        retry: null,
        name: r'jobPhotoProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  JobPhotoProvider call(String jobId, String photoId) =>
      JobPhotoProvider._(argument: (jobId, photoId), from: this);

  @override
  String toString() => r'jobPhotoProvider';
}

@ProviderFor(favorites)
final favoritesProvider = FavoritesProvider._();

final class FavoritesProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<PublicProfile>>,
          List<PublicProfile>,
          FutureOr<List<PublicProfile>>
        >
    with
        $FutureModifier<List<PublicProfile>>,
        $FutureProvider<List<PublicProfile>> {
  FavoritesProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'favoritesProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$favoritesHash();

  @$internal
  @override
  $FutureProviderElement<List<PublicProfile>> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<List<PublicProfile>> create(Ref ref) {
    return favorites(ref);
  }
}

String _$favoritesHash() => r'bd2f4e9b8f424c07a79277a4f08120c0452cf5a7';

/// Past work keyed by provider id.

@ProviderFor(pastWork)
final pastWorkProvider = PastWorkProvider._();

/// Past work keyed by provider id.

final class PastWorkProvider
    extends
        $FunctionalProvider<
          AsyncValue<Map<String, PastWork>>,
          Map<String, PastWork>,
          FutureOr<Map<String, PastWork>>
        >
    with
        $FutureModifier<Map<String, PastWork>>,
        $FutureProvider<Map<String, PastWork>> {
  /// Past work keyed by provider id.
  PastWorkProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'pastWorkProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$pastWorkHash();

  @$internal
  @override
  $FutureProviderElement<Map<String, PastWork>> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<Map<String, PastWork>> create(Ref ref) {
    return pastWork(ref);
  }
}

String _$pastWorkHash() => r'62b92e3bdcdb739a35759defecd9b169eb92fb08';

/// Whether each saved provider is free right now, keyed by provider id. It
/// reloads when the customer is told one is free.

@ProviderFor(savedStatuses)
final savedStatusesProvider = SavedStatusesProvider._();

/// Whether each saved provider is free right now, keyed by provider id. It
/// reloads when the customer is told one is free.

final class SavedStatusesProvider
    extends
        $FunctionalProvider<
          AsyncValue<Map<String, SavedStatus>>,
          Map<String, SavedStatus>,
          FutureOr<Map<String, SavedStatus>>
        >
    with
        $FutureModifier<Map<String, SavedStatus>>,
        $FutureProvider<Map<String, SavedStatus>> {
  /// Whether each saved provider is free right now, keyed by provider id. It
  /// reloads when the customer is told one is free.
  SavedStatusesProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'savedStatusesProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$savedStatusesHash();

  @$internal
  @override
  $FutureProviderElement<Map<String, SavedStatus>> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<Map<String, SavedStatus>> create(Ref ref) {
    return savedStatuses(ref);
  }
}

String _$savedStatusesHash() => r'ebd45c3d2b8fffad83bc6fbbae4da781a96275fe';

/// The customer's regular bookings, soonest visit first.

@ProviderFor(repeats)
final repeatsProvider = RepeatsProvider._();

/// The customer's regular bookings, soonest visit first.

final class RepeatsProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<RepeatPlan>>,
          List<RepeatPlan>,
          FutureOr<List<RepeatPlan>>
        >
    with $FutureModifier<List<RepeatPlan>>, $FutureProvider<List<RepeatPlan>> {
  /// The customer's regular bookings, soonest visit first.
  RepeatsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'repeatsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$repeatsHash();

  @$internal
  @override
  $FutureProviderElement<List<RepeatPlan>> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<List<RepeatPlan>> create(Ref ref) {
    return repeats(ref);
  }
}

String _$repeatsHash() => r'7f0a91bd17a614e3ad73a4fb0c4d5f3b87e66864';

/// The regular booking started from a job, if there is one.

@ProviderFor(jobRepeat)
final jobRepeatProvider = JobRepeatFamily._();

/// The regular booking started from a job, if there is one.

final class JobRepeatProvider
    extends
        $FunctionalProvider<
          AsyncValue<RepeatPlan?>,
          RepeatPlan?,
          FutureOr<RepeatPlan?>
        >
    with $FutureModifier<RepeatPlan?>, $FutureProvider<RepeatPlan?> {
  /// The regular booking started from a job, if there is one.
  JobRepeatProvider._({
    required JobRepeatFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'jobRepeatProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$jobRepeatHash();

  @override
  String toString() {
    return r'jobRepeatProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<RepeatPlan?> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<RepeatPlan?> create(Ref ref) {
    final argument = this.argument as String;
    return jobRepeat(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is JobRepeatProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$jobRepeatHash() => r'b6620e9ee07715bc96e30754ac069498c941af9b';

/// The regular booking started from a job, if there is one.

final class JobRepeatFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<RepeatPlan?>, String> {
  JobRepeatFamily._()
    : super(
        retry: null,
        name: r'jobRepeatProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// The regular booking started from a job, if there is one.

  JobRepeatProvider call(String jobId) =>
      JobRepeatProvider._(argument: jobId, from: this);

  @override
  String toString() => r'jobRepeatProvider';
}

@ProviderFor(providerDetail)
final providerDetailProvider = ProviderDetailFamily._();

final class ProviderDetailProvider
    extends
        $FunctionalProvider<
          AsyncValue<(PublicProfile, List<Review>)>,
          (PublicProfile, List<Review>),
          FutureOr<(PublicProfile, List<Review>)>
        >
    with
        $FutureModifier<(PublicProfile, List<Review>)>,
        $FutureProvider<(PublicProfile, List<Review>)> {
  ProviderDetailProvider._({
    required ProviderDetailFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'providerDetailProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$providerDetailHash();

  @override
  String toString() {
    return r'providerDetailProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<(PublicProfile, List<Review>)> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<(PublicProfile, List<Review>)> create(Ref ref) {
    final argument = this.argument as String;
    return providerDetail(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is ProviderDetailProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$providerDetailHash() => r'14fb5c20ac8d1ecc3e13b0ffeba96c544379ed55';

final class ProviderDetailFamily extends $Family
    with
        $FunctionalFamilyOverride<
          FutureOr<(PublicProfile, List<Review>)>,
          String
        > {
  ProviderDetailFamily._()
    : super(
        retry: null,
        name: r'providerDetailProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  ProviderDetailProvider call(String id) =>
      ProviderDetailProvider._(argument: id, from: this);

  @override
  String toString() => r'providerDetailProvider';
}

/// What the job's provider privately said about the customer, if anything.

@ProviderFor(customerRating)
final customerRatingProvider = CustomerRatingFamily._();

/// What the job's provider privately said about the customer, if anything.

final class CustomerRatingProvider
    extends
        $FunctionalProvider<
          AsyncValue<CustomerRating?>,
          CustomerRating?,
          FutureOr<CustomerRating?>
        >
    with $FutureModifier<CustomerRating?>, $FutureProvider<CustomerRating?> {
  /// What the job's provider privately said about the customer, if anything.
  CustomerRatingProvider._({
    required CustomerRatingFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'customerRatingProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$customerRatingHash();

  @override
  String toString() {
    return r'customerRatingProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<CustomerRating?> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<CustomerRating?> create(Ref ref) {
    final argument = this.argument as String;
    return customerRating(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is CustomerRatingProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$customerRatingHash() => r'09023e3797086aae47ea448bbb50632a97ebda2f';

/// What the job's provider privately said about the customer, if anything.

final class CustomerRatingFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<CustomerRating?>, String> {
  CustomerRatingFamily._()
    : super(
        retry: null,
        name: r'customerRatingProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// What the job's provider privately said about the customer, if anything.

  CustomerRatingProvider call(String jobId) =>
      CustomerRatingProvider._(argument: jobId, from: this);

  @override
  String toString() => r'customerRatingProvider';
}
