import 'package:freezed_annotation/freezed_annotation.dart';

import '../../jobs/domain/job.dart';

part 'chat_models.freezed.dart';
part 'chat_models.g.dart';

/// Kinds of chat message.
abstract final class MessageKind {
  static const text = 'text';
  static const photo = 'photo';
  static const voice = 'voice';
  static const location = 'location';
  static const call = 'call';
}

/// Where a message is on its way to the server. Only messages this app is
/// sending are ever anything but [sent].
enum SendState { sending, failed, sent }

@freezed
abstract class ChatAttachment with _$ChatAttachment {
  const factory ChatAttachment({
    required String id,
    required String type,
    @Default(0) int bytes,
    @Default(0) int durationMs,
  }) = _ChatAttachment;

  factory ChatAttachment.fromJson(Map<String, dynamic> json) =>
      _$ChatAttachmentFromJson(json);
}

@freezed
abstract class ChatPoint with _$ChatPoint {
  const factory ChatPoint({required double lat, required double lng}) =
      _ChatPoint;

  factory ChatPoint.fromJson(Map<String, dynamic> json) =>
      _$ChatPointFromJson(json);
}

@freezed
abstract class ChatCall with _$ChatCall {
  const ChatCall._();

  const factory ChatCall({
    @Default(0) int durationS,
    @Default('answered') String outcome,

    /// A call that started as a video call.
    @Default(false) bool video,
  }) = _ChatCall;

  factory ChatCall.fromJson(Map<String, dynamic> json) =>
      _$ChatCallFromJson(json);

  bool get answered => outcome == 'answered';
}

/// The message a reply answers, as it reads now.
@freezed
abstract class ChatQuote with _$ChatQuote {
  const factory ChatQuote({
    required String id,
    @Default('') String senderId,
    @Default(MessageKind.text) String kind,
    @Default('') String text,
    @Default(false) bool deleted,
  }) = _ChatQuote;

  factory ChatQuote.fromJson(Map<String, dynamic> json) =>
      _$ChatQuoteFromJson(json);
}

@freezed
abstract class ChatMessage with _$ChatMessage {
  const ChatMessage._();

  const factory ChatMessage({
    required String id,
    @Default('') String convId,
    @Default('') String jobId,
    required String senderId,
    @Default(MessageKind.text) String kind,
    @Default('') String body,
    @Default(false) bool masked,
    ChatAttachment? attachment,
    ChatPoint? location,
    @JsonKey(name: 'call') ChatCall? callInfo,

    /// The message this one answers.
    ChatQuote? replyTo,

    /// Each person's reaction, by user ID.
    @Default(<String, String>{}) Map<String, String> reactions,
    String? clientId,
    DateTime? editedAt,
    DateTime? deletedAt,
    required DateTime createdAt,
    @JsonKey(includeFromJson: false, includeToJson: false)
    @Default(SendState.sent)
    SendState state,
    // A photo or voice note still on this phone, shown while it uploads.
    @JsonKey(includeFromJson: false, includeToJson: false)
    List<int>? localBytes,
  }) = _ChatMessage;

  factory ChatMessage.fromJson(Map<String, dynamic> json) =>
      _$ChatMessageFromJson(json);

  bool get deleted => deletedAt != null;

  /// This message as a reply quotes it.
  ChatQuote get quote =>
      ChatQuote(id: id, senderId: senderId, kind: kind, text: body);
}

/// The latest message, for the chats list.
@freezed
abstract class ChatPreview with _$ChatPreview {
  const factory ChatPreview({
    required String senderId,
    @Default(MessageKind.text) String kind,
    @Default('') String text,
    @Default(false) bool deleted,
    required DateTime at,
  }) = _ChatPreview;

  factory ChatPreview.fromJson(Map<String, dynamic> json) =>
      _$ChatPreviewFromJson(json);
}

@freezed
abstract class ChatPerson with _$ChatPerson {
  const factory ChatPerson({required String id, @Default('') String name}) =
      _ChatPerson;

  factory ChatPerson.fromJson(Map<String, dynamic> json) =>
      _$ChatPersonFromJson(json);
}

/// Why a conversation takes no new messages.
abstract final class ClosedReason {
  static const finished = 'finished';
  static const otherProvider = 'other_provider';
  static const blockedByYou = 'blocked_by_you';
  static const unavailable = 'unavailable';

  /// The customer removed the provider from their saved list.
  static const notSaved = 'not_saved';
}

/// One customer and one provider talking about one job, or directly when
/// the customer saved the provider.
@freezed
abstract class Conversation with _$Conversation {
  const Conversation._();

  const factory Conversation({
    required String id,
    @Default('') String jobId,
    @Default(false) bool direct,
    @Default(0) int categoryId,
    @Default('') String serviceId,
    @JsonKey(unknownEnumValue: JobStatus.unknown)
    @Default(JobStatus.unknown)
    JobStatus jobStatus,
    @Default('seeker') String role,
    required ChatPerson other,
    ChatPreview? lastMessage,
    @Default(0) int unread,
    DateTime? otherReadAt,
    @Default(false) bool muted,
    @Default(false) bool canSend,
    @Default('') String closedReason,
    @Default(false) bool blocked,

    /// The other person has the app open. Only filled in for one chat.
    @Default(false) bool otherOnline,
  }) = _Conversation;

  factory Conversation.fromJson(Map<String, dynamic> json) =>
      _$ConversationFromJson(json);

  bool get iAmProvider => role == 'provider';
}

@freezed
abstract class ChatPage with _$ChatPage {
  const factory ChatPage({
    required Conversation conversation,
    @Default(<ChatMessage>[]) List<ChatMessage> messages,
    @Default(false) bool hasMore,
  }) = _ChatPage;

  factory ChatPage.fromJson(Map<String, dynamic> json) =>
      _$ChatPageFromJson(json);
}

@freezed
abstract class IceServer with _$IceServer {
  const factory IceServer({
    @Default(<String>[]) List<String> urls,
    String? username,
    String? credential,
  }) = _IceServer;

  factory IceServer.fromJson(Map<String, dynamic> json) =>
      _$IceServerFromJson(json);
}

/// Reactions offered before the server's list arrives.
const defaultReactions = ['👍', '❤️', '😂', '😮', '😢', '🙏'];

/// Which optional chat features the server has switched on.
@freezed
abstract class ChatSettings with _$ChatSettings {
  const factory ChatSettings({
    @Default(false) bool translation,
    @Default(<IceServer>[]) List<IceServer> iceServers,
    @JsonKey(name: 'edit_window_s') @Default(300) int editWindowSeconds,
    @JsonKey(name: 'max_voice_s') @Default(120) int maxVoiceSeconds,
    @Default(defaultReactions) List<String> reactions,
  }) = _ChatSettings;

  factory ChatSettings.fromJson(Map<String, dynamic> json) =>
      _$ChatSettingsFromJson(json);
}

/// Unread messages, in total and per job.
class ChatUnread {
  const ChatUnread({this.total = 0, this.jobs = const {}});

  factory ChatUnread.fromJson(Map<String, dynamic> json) => ChatUnread(
    total: (json['total'] as num?)?.toInt() ?? 0,
    jobs: {
      for (final e in ((json['jobs'] as Map?) ?? const {}).entries)
        e.key as String: (e.value as num).toInt(),
    },
  );

  final int total;
  final Map<String, int> jobs;

  int forJob(String jobId) => jobs[jobId] ?? 0;
}
