// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'chat_screen.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The chat about a job: with the hired provider, or, before anyone is
/// hired, between the customer and [providerId].

@ProviderFor(jobChat)
final jobChatProvider = JobChatFamily._();

/// The chat about a job: with the hired provider, or, before anyone is
/// hired, between the customer and [providerId].

final class JobChatProvider
    extends
        $FunctionalProvider<
          AsyncValue<Conversation>,
          Conversation,
          FutureOr<Conversation>
        >
    with $FutureModifier<Conversation>, $FutureProvider<Conversation> {
  /// The chat about a job: with the hired provider, or, before anyone is
  /// hired, between the customer and [providerId].
  JobChatProvider._({
    required JobChatFamily super.from,
    required (String, String) super.argument,
  }) : super(
         retry: null,
         name: r'jobChatProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$jobChatHash();

  @override
  String toString() {
    return r'jobChatProvider'
        ''
        '$argument';
  }

  @$internal
  @override
  $FutureProviderElement<Conversation> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<Conversation> create(Ref ref) {
    final argument = this.argument as (String, String);
    return jobChat(ref, argument.$1, argument.$2);
  }

  @override
  bool operator ==(Object other) {
    return other is JobChatProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$jobChatHash() => r'aba76d9a4d7feb011df52aa989a59945614775cb';

/// The chat about a job: with the hired provider, or, before anyone is
/// hired, between the customer and [providerId].

final class JobChatFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<Conversation>, (String, String)> {
  JobChatFamily._()
    : super(
        retry: null,
        name: r'jobChatProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// The chat about a job: with the hired provider, or, before anyone is
  /// hired, between the customer and [providerId].

  JobChatProvider call(String jobId, String providerId) =>
      JobChatProvider._(argument: (jobId, providerId), from: this);

  @override
  String toString() => r'jobChatProvider';
}
