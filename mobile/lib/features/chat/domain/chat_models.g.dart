// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'chat_models.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_ChatAttachment _$ChatAttachmentFromJson(Map<String, dynamic> json) =>
    _ChatAttachment(
      id: json['id'] as String,
      type: json['type'] as String,
      bytes: (json['bytes'] as num?)?.toInt() ?? 0,
      durationMs: (json['duration_ms'] as num?)?.toInt() ?? 0,
    );

Map<String, dynamic> _$ChatAttachmentToJson(_ChatAttachment instance) =>
    <String, dynamic>{
      'id': instance.id,
      'type': instance.type,
      'bytes': instance.bytes,
      'duration_ms': instance.durationMs,
    };

_ChatPoint _$ChatPointFromJson(Map<String, dynamic> json) => _ChatPoint(
  lat: (json['lat'] as num).toDouble(),
  lng: (json['lng'] as num).toDouble(),
);

Map<String, dynamic> _$ChatPointToJson(_ChatPoint instance) =>
    <String, dynamic>{'lat': instance.lat, 'lng': instance.lng};

_ChatCall _$ChatCallFromJson(Map<String, dynamic> json) => _ChatCall(
  durationS: (json['duration_s'] as num?)?.toInt() ?? 0,
  outcome: json['outcome'] as String? ?? 'answered',
  video: json['video'] as bool? ?? false,
);

Map<String, dynamic> _$ChatCallToJson(_ChatCall instance) => <String, dynamic>{
  'duration_s': instance.durationS,
  'outcome': instance.outcome,
  'video': instance.video,
};

_ChatQuote _$ChatQuoteFromJson(Map<String, dynamic> json) => _ChatQuote(
  id: json['id'] as String,
  senderId: json['sender_id'] as String? ?? '',
  kind: json['kind'] as String? ?? MessageKind.text,
  text: json['text'] as String? ?? '',
  deleted: json['deleted'] as bool? ?? false,
);

Map<String, dynamic> _$ChatQuoteToJson(_ChatQuote instance) =>
    <String, dynamic>{
      'id': instance.id,
      'sender_id': instance.senderId,
      'kind': instance.kind,
      'text': instance.text,
      'deleted': instance.deleted,
    };

_ChatMessage _$ChatMessageFromJson(Map<String, dynamic> json) => _ChatMessage(
  id: json['id'] as String,
  convId: json['conv_id'] as String? ?? '',
  jobId: json['job_id'] as String? ?? '',
  senderId: json['sender_id'] as String,
  kind: json['kind'] as String? ?? MessageKind.text,
  body: json['body'] as String? ?? '',
  masked: json['masked'] as bool? ?? false,
  attachment: json['attachment'] == null
      ? null
      : ChatAttachment.fromJson(json['attachment'] as Map<String, dynamic>),
  location: json['location'] == null
      ? null
      : ChatPoint.fromJson(json['location'] as Map<String, dynamic>),
  callInfo: json['call'] == null
      ? null
      : ChatCall.fromJson(json['call'] as Map<String, dynamic>),
  replyTo: json['reply_to'] == null
      ? null
      : ChatQuote.fromJson(json['reply_to'] as Map<String, dynamic>),
  reactions:
      (json['reactions'] as Map<String, dynamic>?)?.map(
        (k, e) => MapEntry(k, e as String),
      ) ??
      const <String, String>{},
  clientId: json['client_id'] as String?,
  editedAt: json['edited_at'] == null
      ? null
      : DateTime.parse(json['edited_at'] as String),
  deletedAt: json['deleted_at'] == null
      ? null
      : DateTime.parse(json['deleted_at'] as String),
  createdAt: DateTime.parse(json['created_at'] as String),
);

Map<String, dynamic> _$ChatMessageToJson(_ChatMessage instance) =>
    <String, dynamic>{
      'id': instance.id,
      'conv_id': instance.convId,
      'job_id': instance.jobId,
      'sender_id': instance.senderId,
      'kind': instance.kind,
      'body': instance.body,
      'masked': instance.masked,
      'attachment': instance.attachment?.toJson(),
      'location': instance.location?.toJson(),
      'call': instance.callInfo?.toJson(),
      'reply_to': instance.replyTo?.toJson(),
      'reactions': instance.reactions,
      'client_id': instance.clientId,
      'edited_at': instance.editedAt?.toIso8601String(),
      'deleted_at': instance.deletedAt?.toIso8601String(),
      'created_at': instance.createdAt.toIso8601String(),
    };

_ChatPreview _$ChatPreviewFromJson(Map<String, dynamic> json) => _ChatPreview(
  senderId: json['sender_id'] as String,
  kind: json['kind'] as String? ?? MessageKind.text,
  text: json['text'] as String? ?? '',
  deleted: json['deleted'] as bool? ?? false,
  at: DateTime.parse(json['at'] as String),
);

Map<String, dynamic> _$ChatPreviewToJson(_ChatPreview instance) =>
    <String, dynamic>{
      'sender_id': instance.senderId,
      'kind': instance.kind,
      'text': instance.text,
      'deleted': instance.deleted,
      'at': instance.at.toIso8601String(),
    };

_ChatPerson _$ChatPersonFromJson(Map<String, dynamic> json) =>
    _ChatPerson(id: json['id'] as String, name: json['name'] as String? ?? '');

Map<String, dynamic> _$ChatPersonToJson(_ChatPerson instance) =>
    <String, dynamic>{'id': instance.id, 'name': instance.name};

_Conversation _$ConversationFromJson(Map<String, dynamic> json) =>
    _Conversation(
      id: json['id'] as String,
      jobId: json['job_id'] as String? ?? '',
      direct: json['direct'] as bool? ?? false,
      categoryId: (json['category_id'] as num?)?.toInt() ?? 0,
      serviceId: json['service_id'] as String? ?? '',
      jobStatus:
          $enumDecodeNullable(
            _$JobStatusEnumMap,
            json['job_status'],
            unknownValue: JobStatus.unknown,
          ) ??
          JobStatus.unknown,
      role: json['role'] as String? ?? 'seeker',
      other: ChatPerson.fromJson(json['other'] as Map<String, dynamic>),
      lastMessage: json['last_message'] == null
          ? null
          : ChatPreview.fromJson(json['last_message'] as Map<String, dynamic>),
      unread: (json['unread'] as num?)?.toInt() ?? 0,
      otherReadAt: json['other_read_at'] == null
          ? null
          : DateTime.parse(json['other_read_at'] as String),
      muted: json['muted'] as bool? ?? false,
      canSend: json['can_send'] as bool? ?? false,
      closedReason: json['closed_reason'] as String? ?? '',
      blocked: json['blocked'] as bool? ?? false,
      otherOnline: json['other_online'] as bool? ?? false,
    );

Map<String, dynamic> _$ConversationToJson(_Conversation instance) =>
    <String, dynamic>{
      'id': instance.id,
      'job_id': instance.jobId,
      'direct': instance.direct,
      'category_id': instance.categoryId,
      'service_id': instance.serviceId,
      'job_status': _$JobStatusEnumMap[instance.jobStatus]!,
      'role': instance.role,
      'other': instance.other.toJson(),
      'last_message': instance.lastMessage?.toJson(),
      'unread': instance.unread,
      'other_read_at': instance.otherReadAt?.toIso8601String(),
      'muted': instance.muted,
      'can_send': instance.canSend,
      'closed_reason': instance.closedReason,
      'blocked': instance.blocked,
      'other_online': instance.otherOnline,
    };

const _$JobStatusEnumMap = {
  JobStatus.broadcasting: 'BROADCASTING',
  JobStatus.escalating: 'ESCALATING',
  JobStatus.manualFallback: 'MANUAL_FALLBACK',
  JobStatus.accepted: 'ACCEPTED',
  JobStatus.inProgress: 'IN_PROGRESS',
  JobStatus.completed: 'COMPLETED',
  JobStatus.cancelled: 'CANCELLED',
  JobStatus.disputed: 'DISPUTED',
  JobStatus.expired: 'EXPIRED',
  JobStatus.unknown: 'UNKNOWN',
};

_ChatPage _$ChatPageFromJson(Map<String, dynamic> json) => _ChatPage(
  conversation: Conversation.fromJson(
    json['conversation'] as Map<String, dynamic>,
  ),
  messages:
      (json['messages'] as List<dynamic>?)
          ?.map((e) => ChatMessage.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const <ChatMessage>[],
  hasMore: json['has_more'] as bool? ?? false,
);

Map<String, dynamic> _$ChatPageToJson(_ChatPage instance) => <String, dynamic>{
  'conversation': instance.conversation.toJson(),
  'messages': instance.messages.map((e) => e.toJson()).toList(),
  'has_more': instance.hasMore,
};

_IceServer _$IceServerFromJson(Map<String, dynamic> json) => _IceServer(
  urls:
      (json['urls'] as List<dynamic>?)?.map((e) => e as String).toList() ??
      const <String>[],
  username: json['username'] as String?,
  credential: json['credential'] as String?,
);

Map<String, dynamic> _$IceServerToJson(_IceServer instance) =>
    <String, dynamic>{
      'urls': instance.urls,
      'username': instance.username,
      'credential': instance.credential,
    };

_ChatSettings _$ChatSettingsFromJson(Map<String, dynamic> json) =>
    _ChatSettings(
      translation: json['translation'] as bool? ?? false,
      iceServers:
          (json['ice_servers'] as List<dynamic>?)
              ?.map((e) => IceServer.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const <IceServer>[],
      editWindowSeconds: (json['edit_window_s'] as num?)?.toInt() ?? 300,
      maxVoiceSeconds: (json['max_voice_s'] as num?)?.toInt() ?? 120,
      reactions:
          (json['reactions'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList() ??
          defaultReactions,
    );

Map<String, dynamic> _$ChatSettingsToJson(_ChatSettings instance) =>
    <String, dynamic>{
      'translation': instance.translation,
      'ice_servers': instance.iceServers.map((e) => e.toJson()).toList(),
      'edit_window_s': instance.editWindowSeconds,
      'max_voice_s': instance.maxVoiceSeconds,
      'reactions': instance.reactions,
    };
