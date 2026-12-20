// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'call.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Watches for incoming calls and keeps track of the one in progress.

@ProviderFor(CallManager)
final callManagerProvider = CallManagerProvider._();

/// Watches for incoming calls and keeps track of the one in progress.
final class CallManagerProvider
    extends $NotifierProvider<CallManager, CallSession?> {
  /// Watches for incoming calls and keeps track of the one in progress.
  CallManagerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'callManagerProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$callManagerHash();

  @$internal
  @override
  CallManager create() => CallManager();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(CallSession? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<CallSession?>(value),
    );
  }
}

String _$callManagerHash() => r'81a7c2dfe7ebbe3c4510eecdefbbd1bba0f7f08f';

/// Watches for incoming calls and keeps track of the one in progress.

abstract class _$CallManager extends $Notifier<CallSession?> {
  CallSession? build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<CallSession?, CallSession?>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<CallSession?, CallSession?>,
              CallSession?,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
