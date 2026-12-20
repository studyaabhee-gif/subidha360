import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../../features/auth/providers/auth_controller.dart';
import '../config/app_config.dart';
import '../providers/core_providers.dart';

part 'realtime.g.dart';

/// Something the server pushed, such as a new chat message.
class RealtimeEvent {
  const RealtimeEvent(this.type, [this.data = const {}]);

  /// Sent by the app itself after a reconnect, so screens reload anything
  /// they may have missed while offline.
  static const reconnected = 'reconnected';

  final String type;
  final Map<String, dynamic> data;
}

/// The live connection to the server.
abstract class Realtime {
  Stream<RealtimeEvent> get events;

  /// Whether the connection is up. Screens fall back to polling when not.
  ValueListenable<bool> get connected;

  void send(Map<String, dynamic> message);

  /// Tells the server which conversation is on screen, so it does not send
  /// notifications about it. Null when none is.
  void viewing(String? conversationId);

  void close();
}

/// Used while signed out, and in tests.
class NoRealtime implements Realtime {
  NoRealtime();

  final _events = StreamController<RealtimeEvent>.broadcast();
  final _connected = ValueNotifier(false);

  @override
  Stream<RealtimeEvent> get events => _events.stream;

  @override
  ValueListenable<bool> get connected => _connected;

  @override
  void send(Map<String, dynamic> message) {}

  @override
  void viewing(String? conversationId) {}

  /// Lets tests play server events.
  void emit(RealtimeEvent event) => _events.add(event);

  @override
  void close() {
    _events.close();
    _connected.dispose();
  }
}

/// A WebSocket that reconnects by itself. It asks the API for a one-minute
/// ticket each time, so the sign-in token never goes into a URL.
class SocketRealtime implements Realtime {
  SocketRealtime(this._dio) {
    _connect();
  }

  static const _heartbeat = Duration(seconds: 25);
  static const _maxBackoff = Duration(seconds: 30);

  final Dio _dio;
  final _events = StreamController<RealtimeEvent>.broadcast();
  final _connected = ValueNotifier(false);
  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _subscription;
  Timer? _ping;
  Timer? _retry;
  var _attempt = 0;
  var _closed = false;
  var _everConnected = false;
  String? _viewing;

  @override
  Stream<RealtimeEvent> get events => _events.stream;

  @override
  ValueListenable<bool> get connected => _connected;

  Uri _socketUri(String ticket) {
    final base = Uri.parse(AppConfig.apiBaseUrl);
    return base.replace(
      scheme: base.scheme == 'https' ? 'wss' : 'ws',
      path: '${base.path.replaceAll(RegExp(r'/$'), '')}/v1/realtime',
      queryParameters: {'ticket': ticket},
    );
  }

  Future<void> _connect() async {
    if (_closed) return;
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/v1/realtime/ticket',
      );
      if (_closed) return;
      final channel = WebSocketChannel.connect(
        _socketUri(response.data!['ticket'] as String),
      );
      await channel.ready;
      if (_closed) {
        channel.sink.close();
        return;
      }
      _channel = channel;
      _subscription = channel.stream.listen(
        _receive,
        onDone: _lost,
        onError: (_) => _lost(),
        cancelOnError: true,
      );
    } catch (_) {
      _scheduleRetry();
    }
  }

  void _receive(dynamic raw) {
    if (raw is! String) return;
    final Map<String, dynamic> json;
    try {
      json = jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      return;
    }
    final type = json['type'] as String? ?? '';
    if (type == 'ready') {
      _attempt = 0;
      _connected.value = true;
      _ping?.cancel();
      _ping = Timer.periodic(_heartbeat, (_) => _sendPing());
      if (_viewing != null) viewing(_viewing);
      if (_everConnected) {
        _events.add(const RealtimeEvent(RealtimeEvent.reconnected));
      }
      _everConnected = true;
      return;
    }
    if (type == 'pong') return;
    final data = json['data'];
    _events.add(
      RealtimeEvent(type, data is Map<String, dynamic> ? data : const {}),
    );
  }

  void _sendPing() => send({'type': 'ping', 'conv': ?_viewing});

  void _lost() {
    _connected.value = false;
    _ping?.cancel();
    _subscription?.cancel();
    _subscription = null;
    _channel = null;
    _scheduleRetry();
  }

  void _scheduleRetry() {
    if (_closed) return;
    _retry?.cancel();
    final seconds = 1 << _attempt.clamp(0, 5);
    _attempt++;
    final wait = Duration(seconds: seconds);
    _retry = Timer(wait > _maxBackoff ? _maxBackoff : wait, _connect);
  }

  @override
  void send(Map<String, dynamic> message) {
    final channel = _channel;
    if (channel == null || !_connected.value) return;
    try {
      channel.sink.add(jsonEncode(message));
    } catch (_) {
      // The listener notices the broken connection and reconnects.
    }
  }

  @override
  void viewing(String? conversationId) {
    _viewing = conversationId;
    send({'type': 'view', 'conv': conversationId ?? ''});
  }

  @override
  void close() {
    _closed = true;
    _retry?.cancel();
    _ping?.cancel();
    _subscription?.cancel();
    _channel?.sink.close();
    _events.close();
    _connected.dispose();
  }
}

/// Who is signed in. Changes only when that person changes, not when their
/// profile is edited, so the connection is not reopened needlessly.
@Riverpod(keepAlive: true)
String? signedInUserId(Ref ref) => ref.watch(authControllerProvider).value?.id;

/// One live connection for the signed-in person. Signing out closes it.
@Riverpod(keepAlive: true)
Realtime realtime(Ref ref) {
  final userId = ref.watch(signedInUserIdProvider);
  final Realtime live = userId == null
      ? NoRealtime()
      : SocketRealtime(ref.watch(dioProvider));
  ref.onDispose(live.close);
  return live;
}

/// The live events, for providers that refresh when something changes.
@Riverpod(keepAlive: true)
Stream<RealtimeEvent> realtimeEvents(Ref ref) =>
    ref.watch(realtimeProvider).events;

/// Reloads a provider when a live event matching [when] arrives, or after a
/// reconnect. A short pause turns a burst of events into one reload.
void reloadOnLive(Ref ref, bool Function(RealtimeEvent event) when) {
  Timer? pending;
  ref.onDispose(() => pending?.cancel());
  ref.listen(realtimeEventsProvider, (_, next) {
    final event = next.value;
    if (event == null ||
        !(event.type == RealtimeEvent.reconnected || when(event))) {
      return;
    }
    pending?.cancel();
    pending = Timer(const Duration(milliseconds: 400), ref.invalidateSelf);
  });
}

/// The server's "notify" event: a notification was just saved for this
/// person. [jobId], when given, limits it to notifications about that job.
bool isNotice(RealtimeEvent event, {String? jobId, bool aboutAJob = false}) {
  if (event.type != 'notify') return false;
  final about = event.data['job_id'] as String? ?? '';
  if (jobId != null) return about == jobId;
  return !aboutAJob || about.isNotEmpty;
}
