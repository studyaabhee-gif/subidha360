// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'realtime.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Who is signed in. Changes only when that person changes, not when their
/// profile is edited, so the connection is not reopened needlessly.

@ProviderFor(signedInUserId)
final signedInUserIdProvider = SignedInUserIdProvider._();

/// Who is signed in. Changes only when that person changes, not when their
/// profile is edited, so the connection is not reopened needlessly.

final class SignedInUserIdProvider
    extends $FunctionalProvider<String?, String?, String?>
    with $Provider<String?> {
  /// Who is signed in. Changes only when that person changes, not when their
  /// profile is edited, so the connection is not reopened needlessly.
  SignedInUserIdProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'signedInUserIdProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$signedInUserIdHash();

  @$internal
  @override
  $ProviderElement<String?> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  String? create(Ref ref) {
    return signedInUserId(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(String? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<String?>(value),
    );
  }
}

String _$signedInUserIdHash() => r'363c1ce73d6b8831066b4dd1af61c8fcffb74472';

/// One live connection for the signed-in person. Signing out closes it.

@ProviderFor(realtime)
final realtimeProvider = RealtimeProvider._();

/// One live connection for the signed-in person. Signing out closes it.

final class RealtimeProvider
    extends $FunctionalProvider<Realtime, Realtime, Realtime>
    with $Provider<Realtime> {
  /// One live connection for the signed-in person. Signing out closes it.
  RealtimeProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'realtimeProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$realtimeHash();

  @$internal
  @override
  $ProviderElement<Realtime> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  Realtime create(Ref ref) {
    return realtime(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(Realtime value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<Realtime>(value),
    );
  }
}

String _$realtimeHash() => r'91ce1eed35b9e2c326ade26713f7d4dfaed6021c';

/// The live events, for providers that refresh when something changes.

@ProviderFor(realtimeEvents)
final realtimeEventsProvider = RealtimeEventsProvider._();

/// The live events, for providers that refresh when something changes.

final class RealtimeEventsProvider
    extends
        $FunctionalProvider<
          AsyncValue<RealtimeEvent>,
          RealtimeEvent,
          Stream<RealtimeEvent>
        >
    with $FutureModifier<RealtimeEvent>, $StreamProvider<RealtimeEvent> {
  /// The live events, for providers that refresh when something changes.
  RealtimeEventsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'realtimeEventsProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$realtimeEventsHash();

  @$internal
  @override
  $StreamProviderElement<RealtimeEvent> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<RealtimeEvent> create(Ref ref) {
    return realtimeEvents(ref);
  }
}

String _$realtimeEventsHash() => r'225ac8209a451f9fa2b1649702a287ed7fa4e939';
