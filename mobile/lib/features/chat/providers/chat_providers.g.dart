// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'chat_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The signed-in person's chats, latest first.

@ProviderFor(conversations)
final conversationsProvider = ConversationsProvider._();

/// The signed-in person's chats, latest first.

final class ConversationsProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<Conversation>>,
          List<Conversation>,
          FutureOr<List<Conversation>>
        >
    with
        $FutureModifier<List<Conversation>>,
        $FutureProvider<List<Conversation>> {
  /// The signed-in person's chats, latest first.
  ConversationsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'conversationsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$conversationsHash();

  @$internal
  @override
  $FutureProviderElement<List<Conversation>> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<List<Conversation>> create(Ref ref) {
    return conversations(ref);
  }
}

String _$conversationsHash() => r'bc55406575b5611f45db19d851e5fc10cd56a593';

/// Unread messages, for badges. Checks every minute while the live
/// connection is down.

@ProviderFor(chatUnread)
final chatUnreadProvider = ChatUnreadProvider._();

/// Unread messages, for badges. Checks every minute while the live
/// connection is down.

final class ChatUnreadProvider
    extends
        $FunctionalProvider<
          AsyncValue<ChatUnread>,
          ChatUnread,
          FutureOr<ChatUnread>
        >
    with $FutureModifier<ChatUnread>, $FutureProvider<ChatUnread> {
  /// Unread messages, for badges. Checks every minute while the live
  /// connection is down.
  ChatUnreadProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'chatUnreadProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$chatUnreadHash();

  @$internal
  @override
  $FutureProviderElement<ChatUnread> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<ChatUnread> create(Ref ref) {
    return chatUnread(ref);
  }
}

String _$chatUnreadHash() => r'a7f3e3596c3781d1bb4a13a59d5f174aa1582807';

@ProviderFor(chatSettings)
final chatSettingsProvider = ChatSettingsProvider._();

final class ChatSettingsProvider
    extends
        $FunctionalProvider<
          AsyncValue<ChatSettings>,
          ChatSettings,
          FutureOr<ChatSettings>
        >
    with $FutureModifier<ChatSettings>, $FutureProvider<ChatSettings> {
  ChatSettingsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'chatSettingsProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$chatSettingsHash();

  @$internal
  @override
  $FutureProviderElement<ChatSettings> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<ChatSettings> create(Ref ref) {
    return chatSettings(ref);
  }
}

String _$chatSettingsHash() => r'fc04c2318f1e1dc8a0dbb7c518dcca95af72adde';

/// One open conversation: its messages, kept current by live events.

@ProviderFor(ChatController)
final chatControllerProvider = ChatControllerFamily._();

/// One open conversation: its messages, kept current by live events.
final class ChatControllerProvider
    extends $AsyncNotifierProvider<ChatController, ChatState> {
  /// One open conversation: its messages, kept current by live events.
  ChatControllerProvider._({
    required ChatControllerFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'chatControllerProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$chatControllerHash();

  @override
  String toString() {
    return r'chatControllerProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  ChatController create() => ChatController();

  @override
  bool operator ==(Object other) {
    return other is ChatControllerProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$chatControllerHash() => r'd8d8b8e78eee320471244122ff54c1719aa3ed4e';

/// One open conversation: its messages, kept current by live events.

final class ChatControllerFamily extends $Family
    with
        $ClassFamilyOverride<
          ChatController,
          AsyncValue<ChatState>,
          ChatState,
          FutureOr<ChatState>,
          String
        > {
  ChatControllerFamily._()
    : super(
        retry: null,
        name: r'chatControllerProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// One open conversation: its messages, kept current by live events.

  ChatControllerProvider call(String id) =>
      ChatControllerProvider._(argument: id, from: this);

  @override
  String toString() => r'chatControllerProvider';
}

/// One open conversation: its messages, kept current by live events.

abstract class _$ChatController extends $AsyncNotifier<ChatState> {
  late final _$args = ref.$arg as String;
  String get id => _$args;

  FutureOr<ChatState> build(String id);
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<AsyncValue<ChatState>, ChatState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AsyncValue<ChatState>, ChatState>,
              AsyncValue<ChatState>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, () => build(_$args));
  }
}
