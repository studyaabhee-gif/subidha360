import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/realtime/realtime.dart';
import '../../auth/providers/auth_controller.dart';
import '../data/chat_repository.dart';
import '../domain/chat_models.dart';

part 'chat_providers.g.dart';

void _reloadOn(Ref ref, Set<String> types) =>
    reloadOnLive(ref, (event) => types.contains(event.type));

const _chatEvents = {
  'chat.message',
  'chat.updated',
  'chat.read',
  'chat.changed',
};

/// The signed-in person's chats, latest first.
@riverpod
Future<List<Conversation>> conversations(Ref ref) {
  _reloadOn(ref, _chatEvents);
  return ref.watch(chatRepositoryProvider).conversations();
}

/// Unread messages, for badges. Checks every minute while the live
/// connection is down.
@riverpod
Future<ChatUnread> chatUnread(Ref ref) {
  _reloadOn(ref, const {'chat.message', 'chat.read'});
  final live = ref.watch(realtimeProvider);
  final poll = Timer.periodic(const Duration(minutes: 1), (_) {
    if (!live.connected.value) ref.invalidateSelf();
  });
  ref.onDispose(poll.cancel);
  return ref.watch(chatRepositoryProvider).unread();
}

@Riverpod(keepAlive: true)
Future<ChatSettings> chatSettings(Ref ref) =>
    ref.watch(chatRepositoryProvider).settings();

class ChatState {
  const ChatState({
    required this.conversation,
    required this.messages,
    this.hasMore = false,
    this.loadingOlder = false,
    this.otherTyping = false,
    this.translations = const {},
    this.replyingTo,
  });

  final Conversation conversation;

  /// Oldest first.
  final List<ChatMessage> messages;
  final bool hasMore;
  final bool loadingOlder;
  final bool otherTyping;

  /// Translated text by message ID.
  final Map<String, String> translations;

  /// The message the next one sent will answer.
  final ChatMessage? replyingTo;

  static const _same = Object();

  ChatState copyWith({
    Conversation? conversation,
    List<ChatMessage>? messages,
    bool? hasMore,
    bool? loadingOlder,
    bool? otherTyping,
    Map<String, String>? translations,
    Object? replyingTo = _same,
  }) => ChatState(
    conversation: conversation ?? this.conversation,
    messages: messages ?? this.messages,
    hasMore: hasMore ?? this.hasMore,
    loadingOlder: loadingOlder ?? this.loadingOlder,
    otherTyping: otherTyping ?? this.otherTyping,
    translations: translations ?? this.translations,
    replyingTo: identical(replyingTo, _same)
        ? this.replyingTo
        : replyingTo as ChatMessage?,
  );
}

final _random = Random.secure();

/// An ID for a message this phone is sending, so a retry is not stored
/// twice.
String newClientId() =>
    List.generate(16, (_) => _random.nextInt(16).toRadixString(16)).join();

/// One open conversation: its messages, kept current by live events.
@riverpod
class ChatController extends _$ChatController {
  static const _typingEvery = Duration(seconds: 3);
  static const _typingShowsFor = Duration(seconds: 6);

  Timer? _typingOff;
  Timer? _readSoon;
  DateTime _typingSentAt = DateTime(2000);

  ChatRepository get _repo => ref.read(chatRepositoryProvider);

  String get _me => ref.read(authControllerProvider).value?.id ?? '';

  @override
  Future<ChatState> build(String id) async {
    final live = ref.watch(realtimeProvider);
    final subscription = live.events.listen(_onEvent);
    live.viewing(id);
    // Without the live connection, look for new messages now and then.
    final poll = Timer.periodic(const Duration(seconds: 15), (_) {
      if (!live.connected.value) _catchUp();
    });
    ref.onDispose(() {
      subscription.cancel();
      poll.cancel();
      _typingOff?.cancel();
      _readSoon?.cancel();
      live.viewing(null);
    });
    final page = await ref.watch(chatRepositoryProvider).messages(id);
    _markReadSoon();
    return ChatState(
      conversation: page.conversation,
      messages: page.messages,
      hasMore: page.hasMore,
    );
  }

  ChatState? get _now => state.value;

  void _set(ChatState next) => state = AsyncData(next);

  void _onEvent(RealtimeEvent event) {
    final now = _now;
    if (now == null) return;
    if (event.type == RealtimeEvent.reconnected) {
      _catchUp();
      return;
    }
    if (event.type == 'presence') {
      final online = event.data['online'] == true;
      if (event.data['user_id'] == now.conversation.other.id &&
          online != now.conversation.otherOnline) {
        _set(
          now.copyWith(
            conversation: now.conversation.copyWith(otherOnline: online),
          ),
        );
      }
      return;
    }
    if (event.data['conv_id'] != id) return;
    switch (event.type) {
      case 'chat.message' || 'chat.updated':
        final message = ChatMessage.fromJson(
          event.data['message'] as Map<String, dynamic>,
        );
        final fromOther = message.senderId != _me;
        // Someone who sends a new message has seen everything before it, as
        // the server also records.
        final readAt = now.conversation.otherReadAt;
        final fresh = fromOther && event.type == 'chat.message';
        final seenNow =
            fresh && (readAt == null || readAt.isBefore(message.createdAt));
        var conversation = now.conversation;
        if (seenNow) {
          conversation = conversation.copyWith(otherReadAt: message.createdAt);
        }
        // Whoever just sent something has the app open.
        if (fresh) conversation = conversation.copyWith(otherOnline: true);
        _set(
          now.copyWith(
            messages: _merge(now.messages, [message]),
            otherTyping: fresh ? false : now.otherTyping,
            conversation: conversation,
          ),
        );
        if (fromOther) _markReadSoon();
      case 'chat.read':
        if (event.data['user_id'] == _me) return;
        final at = DateTime.tryParse(event.data['at'] as String? ?? '');
        _set(
          now.copyWith(
            conversation: now.conversation.copyWith(otherReadAt: at),
          ),
        );
      case 'chat.typing':
        _typingOff?.cancel();
        _set(
          now.copyWith(
            otherTyping: true,
            conversation: now.conversation.copyWith(otherOnline: true),
          ),
        );
        _typingOff = Timer(_typingShowsFor, () {
          final latest = _now;
          if (latest != null) _set(latest.copyWith(otherTyping: false));
        });
      case 'chat.changed':
        _reloadConversation();
    }
  }

  /// Puts messages in order, replacing ones already shown, including this
  /// phone's own pending copy of a message the server now confirms.
  List<ChatMessage> _merge(List<ChatMessage> current, List<ChatMessage> add) {
    final rows = [...current];
    for (final message in add) {
      final index = rows.indexWhere(
        (m) =>
            m.id == message.id ||
            (message.clientId != null &&
                message.clientId!.isNotEmpty &&
                m.clientId == message.clientId),
      );
      if (index >= 0) {
        // Keep the local bytes so a photo just sent does not reload.
        rows[index] = message.copyWith(localBytes: rows[index].localBytes);
      } else {
        rows.add(message);
      }
      // Replies quoting a changed message show it as it is now.
      for (var i = 0; i < rows.length; i++) {
        final quote = rows[i].replyTo;
        if (quote == null || quote.id != message.id) continue;
        rows[i] = rows[i].copyWith(
          replyTo: quote.copyWith(
            text: message.deleted ? '' : message.body,
            deleted: message.deleted,
          ),
        );
      }
    }
    rows.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return rows;
  }

  Future<void> _catchUp() async {
    try {
      final page = await _repo.messages(id);
      final now = _now;
      if (now == null) return;
      _set(
        now.copyWith(
          conversation: page.conversation,
          messages: _merge(now.messages, page.messages),
        ),
      );
      _markReadSoon();
    } catch (_) {
      // Tried again on the next poll or reconnect.
    }
  }

  Future<void> _reloadConversation() async {
    try {
      final conversation = await _repo.conversation(id);
      final now = _now;
      if (now != null) _set(now.copyWith(conversation: conversation));
    } catch (_) {}
  }

  void _markReadSoon() {
    _readSoon?.cancel();
    _readSoon = Timer(const Duration(milliseconds: 300), () {
      _repo.markRead(id).ignore();
    });
  }

  /// Loads the messages before the oldest shown.
  Future<void> loadOlder() async {
    final now = _now;
    if (now == null || !now.hasMore || now.loadingOlder) return;
    _set(now.copyWith(loadingOlder: true));
    try {
      final page = await _repo.messages(id, before: now.messages.first.id);
      final latest = _now!;
      _set(
        latest.copyWith(
          messages: _merge(latest.messages, page.messages),
          hasMore: page.hasMore,
          loadingOlder: false,
        ),
      );
    } catch (_) {
      final latest = _now;
      if (latest != null) _set(latest.copyWith(loadingOlder: false));
      rethrow;
    }
  }

  /// Tells the other person this one is typing, at most every few seconds.
  void typing() {
    final now = DateTime.now();
    if (now.difference(_typingSentAt) < _typingEvery) return;
    _typingSentAt = now;
    ref.read(realtimeProvider).send({'type': 'typing', 'conv': id});
  }

  Future<ChatMessage> sendText(String body) => _send(
    ChatMessage(id: '', senderId: _me, body: body, createdAt: _clock()),
  );

  Future<ChatMessage> sendPhoto(Uint8List bytes, {String caption = ''}) =>
      _send(
        ChatMessage(
          id: '',
          senderId: _me,
          kind: MessageKind.photo,
          body: caption,
          attachment: ChatAttachment(
            id: '',
            type: 'image/jpeg',
            bytes: bytes.length,
          ),
          localBytes: bytes,
          createdAt: _clock(),
        ),
      );

  Future<ChatMessage> sendVoice(Uint8List bytes, int durationMs) => _send(
    ChatMessage(
      id: '',
      senderId: _me,
      kind: MessageKind.voice,
      attachment: ChatAttachment(
        id: '',
        type: 'audio/wav',
        bytes: bytes.length,
        durationMs: durationMs,
      ),
      localBytes: bytes,
      createdAt: _clock(),
    ),
  );

  Future<ChatMessage> sendLocation(double lat, double lng) => _send(
    ChatMessage(
      id: '',
      senderId: _me,
      kind: MessageKind.location,
      location: ChatPoint(lat: lat, lng: lng),
      createdAt: _clock(),
    ),
  );

  /// Makes the next message sent an answer to [message].
  void replyTo(ChatMessage message) {
    final now = _now;
    if (now != null) _set(now.copyWith(replyingTo: message));
  }

  void cancelReply() {
    final now = _now;
    if (now != null && now.replyingTo != null) {
      _set(now.copyWith(replyingTo: null));
    }
  }

  /// Sets this person's reaction to [message], or takes it away when
  /// [emoji] is null. Shows at once and goes back if the server refuses.
  Future<void> react(ChatMessage message, String? emoji) async {
    final me = _me;
    ChatMessage withMine(ChatMessage m, String? e) => m.copyWith(
      reactions: {
        for (final r in m.reactions.entries)
          if (r.key != me) r.key: r.value,
        me: ?e,
      },
    );
    void show(ChatMessage Function(ChatMessage) change) {
      final now = _now;
      if (now == null) return;
      _set(
        now.copyWith(
          messages: [
            for (final m in now.messages) m.id == message.id ? change(m) : m,
          ],
        ),
      );
    }

    final before = message.reactions[me];
    show((m) => withMine(m, emoji));
    try {
      final updated = await _repo.react(id, message.id, emoji);
      final now = _now;
      if (now != null) {
        _set(now.copyWith(messages: _merge(now.messages, [updated])));
      }
    } catch (_) {
      show((m) => withMine(m, before));
      rethrow;
    }
  }

  /// Sends a message that failed before.
  Future<ChatMessage> retry(ChatMessage failed) => _send(failed);

  DateTime _clock() => DateTime.now().toUtc();

  Future<ChatMessage> _send(ChatMessage draft) async {
    final clientId = draft.clientId ?? newClientId();
    // A new message answers whatever the person chose to reply to; a retry
    // keeps the quote it had.
    final answering = draft.clientId == null ? _now?.replyingTo : null;
    if (answering != null) cancelReply();
    final pending = draft.copyWith(
      id: draft.id.isEmpty ? 'local-$clientId' : draft.id,
      clientId: clientId,
      state: SendState.sending,
      replyTo: answering?.quote ?? draft.replyTo,
    );
    _replaceOrAdd(pending);
    try {
      String? attachmentId;
      final bytes = draft.localBytes;
      if (bytes != null) {
        final uploaded = await _repo.upload(
          id,
          Uint8List.fromList(bytes),
          kind: draft.kind,
          durationMs: draft.kind == MessageKind.voice
              ? draft.attachment?.durationMs
              : null,
        );
        attachmentId = uploaded.id;
      }
      final sent = await _repo.send(
        id,
        kind: draft.kind,
        body: draft.body,
        attachmentId: attachmentId,
        location: draft.location,
        call: draft.callInfo,
        replyTo: pending.replyTo?.id,
        clientId: clientId,
      );
      final now = _now;
      if (now != null) {
        _set(
          now.copyWith(
            messages: _merge(
              now.messages.where((m) => m.id != pending.id).toList(),
              [sent.copyWith(localBytes: bytes)],
            ),
          ),
        );
      }
      return sent;
    } catch (_) {
      _replaceOrAdd(pending.copyWith(state: SendState.failed));
      rethrow;
    }
  }

  void _replaceOrAdd(ChatMessage message) {
    final now = _now;
    if (now == null) return;
    final rows = [...now.messages];
    final index = rows.indexWhere((m) => m.clientId == message.clientId);
    if (index >= 0) {
      rows[index] = message;
    } else {
      rows.add(message);
    }
    _set(now.copyWith(messages: rows));
  }

  /// Forgets a message that failed to send.
  void discard(ChatMessage failed) {
    final now = _now;
    if (now == null) return;
    _set(
      now.copyWith(
        messages: now.messages.where((m) => m.id != failed.id).toList(),
      ),
    );
  }

  Future<void> edit(ChatMessage message, String body) async {
    final updated = await _repo.edit(id, message.id, body);
    final now = _now;
    if (now != null) {
      final translations = {...now.translations}..remove(message.id);
      _set(
        now.copyWith(
          messages: _merge(now.messages, [updated]),
          translations: translations,
        ),
      );
    }
  }

  Future<void> delete(ChatMessage message) async {
    final updated = await _repo.delete(id, message.id);
    final now = _now;
    if (now != null) {
      _set(now.copyWith(messages: _merge(now.messages, [updated])));
    }
  }

  Future<String> translate(ChatMessage message, String to) async {
    final cached = _now?.translations[message.id];
    if (cached != null) return cached;
    final text = await _repo.translate(id, message.id, to);
    final now = _now;
    if (now != null) {
      _set(now.copyWith(translations: {...now.translations, message.id: text}));
    }
    return text;
  }

  /// Hides a translation again.
  void showOriginal(ChatMessage message) {
    final now = _now;
    if (now == null) return;
    _set(now.copyWith(translations: {...now.translations}..remove(message.id)));
  }

  Future<void> report(ChatMessage message, String reason, String details) =>
      _repo.report(id, message.id, reason, details);

  Future<void> setMuted(bool muted) async {
    final conversation = await _repo.setMuted(id, muted);
    final now = _now;
    if (now != null) _set(now.copyWith(conversation: conversation));
  }

  Future<void> setBlocked(bool blocked) async {
    final conversation = await _repo.setBlocked(id, blocked);
    final now = _now;
    if (now != null) _set(now.copyWith(conversation: conversation));
  }
}
