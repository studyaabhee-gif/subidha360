// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'chat_media.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// A photo or voice note from a chat. Kept for a few minutes after the last
/// screen showing it closes, so scrolling back and forth does not reload it.

@ProviderFor(chatFile)
final chatFileProvider = ChatFileFamily._();

/// A photo or voice note from a chat. Kept for a few minutes after the last
/// screen showing it closes, so scrolling back and forth does not reload it.

final class ChatFileProvider
    extends
        $FunctionalProvider<
          AsyncValue<Uint8List>,
          Uint8List,
          FutureOr<Uint8List>
        >
    with $FutureModifier<Uint8List>, $FutureProvider<Uint8List> {
  /// A photo or voice note from a chat. Kept for a few minutes after the last
  /// screen showing it closes, so scrolling back and forth does not reload it.
  ChatFileProvider._({
    required ChatFileFamily super.from,
    required (String, String) super.argument,
  }) : super(
         retry: null,
         name: r'chatFileProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$chatFileHash();

  @override
  String toString() {
    return r'chatFileProvider'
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
    return chatFile(ref, argument.$1, argument.$2);
  }

  @override
  bool operator ==(Object other) {
    return other is ChatFileProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$chatFileHash() => r'f53c6d74e38916fb97ff8f642457ce593b0d0bff';

/// A photo or voice note from a chat. Kept for a few minutes after the last
/// screen showing it closes, so scrolling back and forth does not reload it.

final class ChatFileFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<Uint8List>, (String, String)> {
  ChatFileFamily._()
    : super(
        retry: null,
        name: r'chatFileProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// A photo or voice note from a chat. Kept for a few minutes after the last
  /// screen showing it closes, so scrolling back and forth does not reload it.

  ChatFileProvider call(String convId, String fileId) =>
      ChatFileProvider._(argument: (convId, fileId), from: this);

  @override
  String toString() => r'chatFileProvider';
}
