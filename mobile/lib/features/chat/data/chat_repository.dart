import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/providers/core_providers.dart';
import '../domain/chat_models.dart';

part 'chat_repository.g.dart';

class ChatRepository {
  ChatRepository(this._dio);

  final Dio _dio;

  Future<List<Conversation>> conversations() => apiCall(() async {
    final response = await _dio.get<List<dynamic>>('/v1/chats');
    return response.data!
        .map((row) => Conversation.fromJson(row as Map<String, dynamic>))
        .toList();
  });

  Future<ChatUnread> unread() => apiCall(() async {
    final response = await _dio.get<Map<String, dynamic>>('/v1/chats/unread');
    return ChatUnread.fromJson(response.data!);
  });

  Future<ChatSettings> settings() => apiCall(() async {
    final response = await _dio.get<Map<String, dynamic>>('/v1/chats/settings');
    return ChatSettings.fromJson(response.data!);
  });

  /// Opens the chat about a job. A customer names the provider, or gets the
  /// one they hired; a provider always talks for themselves.
  Future<Conversation> start(String jobId, {String? providerId}) =>
      apiCall(() async {
        final response = await _dio.post<Map<String, dynamic>>(
          '/v1/jobs/$jobId/chat',
          data: {'provider_id': providerId ?? ''},
        );
        return Conversation.fromJson(response.data!);
      });

  /// Opens the customer's direct chat with a provider they saved.
  Future<Conversation> startDirect(String providerId) => apiCall(() async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/v1/me/favorites/$providerId/chat',
    );
    return Conversation.fromJson(response.data!);
  });

  Future<Conversation> conversation(String id) => apiCall(() async {
    final response = await _dio.get<Map<String, dynamic>>('/v1/chats/$id');
    return Conversation.fromJson(response.data!);
  });

  /// The latest messages, or those before [before] for scrolling back.
  Future<ChatPage> messages(String id, {String? before}) => apiCall(() async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/v1/chats/$id/messages',
      queryParameters: {'before': ?before},
    );
    return ChatPage.fromJson(response.data!);
  });

  Future<ChatMessage> send(
    String id, {
    String kind = MessageKind.text,
    String body = '',
    String? attachmentId,
    ChatPoint? location,
    ChatCall? call,
    String? replyTo,
    required String clientId,
  }) => apiCall(() async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/v1/chats/$id/messages',
      data: {
        'kind': kind,
        'body': body,
        'attachment_id': ?attachmentId,
        'location': ?location?.toJson(),
        'call': ?call?.toJson(),
        'client_id': clientId,
        'reply_to': ?replyTo,
      },
    );
    return ChatMessage.fromJson(response.data!);
  });

  /// Uploads a photo or voice note ([kind]) before sending it.
  Future<ChatAttachment> upload(
    String id,
    Uint8List bytes, {
    required String kind,
    int? durationMs,
  }) => apiCall(() async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/v1/chats/$id/files',
      queryParameters: {'kind': kind, 'duration_ms': ?durationMs},
      // Bytes rather than a stream, so a retry after renewing the session
      // can send them again.
      data: bytes,
      options: Options(contentType: 'application/octet-stream'),
    );
    return ChatAttachment.fromJson(response.data!);
  });

  Future<Uint8List> file(String id, String fileId) => apiCall(() async {
    final response = await _dio.get<List<int>>(
      '/v1/chats/$id/files/$fileId',
      options: Options(responseType: ResponseType.bytes),
    );
    return Uint8List.fromList(response.data!);
  });

  Future<void> markRead(String id) =>
      apiCall(() => _dio.post<void>('/v1/chats/$id/read'));

  Future<ChatMessage> edit(String id, String messageId, String body) =>
      apiCall(() async {
        final response = await _dio.patch<Map<String, dynamic>>(
          '/v1/chats/$id/messages/$messageId',
          data: {'body': body},
        );
        return ChatMessage.fromJson(response.data!);
      });

  Future<ChatMessage> delete(String id, String messageId) => apiCall(() async {
    final response = await _dio.delete<Map<String, dynamic>>(
      '/v1/chats/$id/messages/$messageId',
    );
    return ChatMessage.fromJson(response.data!);
  });

  /// Sets this person's reaction to a message, or takes it away when
  /// [emoji] is null.
  Future<ChatMessage> react(String id, String messageId, String? emoji) =>
      apiCall(() async {
        final path = '/v1/chats/$id/messages/$messageId/reaction';
        final response = emoji == null
            ? await _dio.delete<Map<String, dynamic>>(path)
            : await _dio.put<Map<String, dynamic>>(
                path,
                data: {'emoji': emoji},
              );
        return ChatMessage.fromJson(response.data!);
      });

  Future<void> report(
    String id,
    String messageId,
    String reason,
    String details,
  ) => apiCall(
    () => _dio.post<void>(
      '/v1/chats/$id/messages/$messageId/report',
      data: {'reason': reason, 'details': details},
    ),
  );

  Future<String> translate(String id, String messageId, String to) =>
      apiCall(() async {
        final response = await _dio.post<Map<String, dynamic>>(
          '/v1/chats/$id/messages/$messageId/translate',
          data: {'to': to},
        );
        return response.data!['text'] as String;
      });

  Future<Conversation> setBlocked(String id, bool blocked) => apiCall(() async {
    final path = '/v1/chats/$id/block';
    final response = blocked
        ? await _dio.put<Map<String, dynamic>>(path)
        : await _dio.delete<Map<String, dynamic>>(path);
    return Conversation.fromJson(response.data!);
  });

  Future<Conversation> setMuted(String id, bool muted) => apiCall(() async {
    final path = '/v1/chats/$id/mute';
    final response = muted
        ? await _dio.put<Map<String, dynamic>>(path)
        : await _dio.delete<Map<String, dynamic>>(path);
    return Conversation.fromJson(response.data!);
  });
}

@Riverpod(keepAlive: true)
ChatRepository chatRepository(Ref ref) =>
    ChatRepository(ref.watch(dioProvider));
