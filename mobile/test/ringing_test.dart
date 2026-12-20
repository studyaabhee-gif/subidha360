import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:subidha360/core/providers/core_providers.dart';
import 'package:subidha360/core/realtime/realtime.dart';
import 'package:subidha360/features/chat/domain/chat_models.dart';
import 'package:subidha360/features/chat/presentation/call.dart';
import 'package:subidha360/features/chat/providers/chat_providers.dart';
import 'package:subidha360/features/chat/ringing.dart';

class TestRealtime implements Realtime {
  final _events = StreamController<RealtimeEvent>.broadcast();
  final _connected = ValueNotifier(false);
  final sent = <Map<String, dynamic>>[];

  void emit(String type, Map<String, dynamic> data) =>
      _events.add(RealtimeEvent(type, data));

  set isConnected(bool value) => _connected.value = value;

  /// The call actions sent, in order.
  List<String> get actions => [
    for (final m in sent)
      if (m['type'] == 'call') '${(m['data'] as Map)['action']}',
  ];

  @override
  Stream<RealtimeEvent> get events => _events.stream;

  @override
  ValueListenable<bool> get connected => _connected;

  @override
  void send(Map<String, dynamic> message) => sent.add(message);

  @override
  void viewing(String? conversationId) {}

  @override
  void close() {}
}

class FakeRinger implements NativeRinger {
  Ring? answered;
  final ended = <String>[];
  final choices = StreamController<RingAction>.broadcast();

  @override
  Stream<RingAction> get actions => choices.stream;

  @override
  Future<Ring?> answeredWhileClosed() async => answered;

  @override
  Future<void> end(String callId) async => ended.add(callId);
}

/// Refuses every request, so nothing waits on a network.
class Offline implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) => throw DioException.connectionError(
    requestOptions: options,
    reason: 'offline',
  );

  @override
  void close({bool force = false}) {}
}

Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 30));

/// Waits until [ok] holds, for up to five seconds, since a busy test run is slow.
Future<void> until(bool Function() ok) async {
  for (var i = 0; i < 500 && !ok(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}

Ring ring(String callId) => Ring(
  callId: callId,
  convId: 'conv1',
  caller: 'Sita',
  sentAt: DateTime.now(),
);

Map<String, dynamic> offer(String callId) => {
  'action': 'offer',
  'call_id': callId,
  'conv_id': 'conv1',
  'sdp': {'type': 'offer', 'sdp': 'v=0'},
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late TestRealtime live;
  late FakeRinger ringer;

  setUp(() {
    live = TestRealtime();
    ringer = FakeRinger();
  });

  ProviderContainer start() {
    final c = ProviderContainer(
      overrides: [
        realtimeProvider.overrideWithValue(live),
        nativeRingerProvider.overrideWithValue(ringer),
        chatSettingsProvider.overrideWith((_) async => const ChatSettings()),
        dioProvider.overrideWithValue(Dio()..httpClientAdapter = Offline()),
      ],
    );
    addTearDown(c.dispose);
    c.listen(callManagerProvider, (_, _) {});
    return c;
  }

  group('Ring', () {
    test('knows a video call', () {
      final r = Ring.from({'call_id': 'c1', 'conv_id': 'conv1', 'video': '1'})!;
      expect(r.video, isTrue);
      expect(Ring.from(r.extra)!.video, isTrue);
      expect(Ring.from({'call_id': 'c1', 'conv_id': 'conv1'})!.video, isFalse);
    });

    test('reads a call push', () {
      final r = Ring.from({
        'call_id': 'c1',
        'conv_id': 'conv1',
        'caller': 'Sita',
        'sent_at': '${DateTime.now().millisecondsSinceEpoch}',
      })!;
      expect(
        (r.callId, r.convId, r.caller, r.stale),
        ('c1', 'conv1', 'Sita', false),
      );
    });

    test('ignores pushes that are not calls, and old rings', () {
      expect(Ring.from({'type': 'job.started'}), isNull);
      final old = DateTime.now().subtract(const Duration(minutes: 5));
      expect(
        Ring.from({
          'call_id': 'c1',
          'conv_id': 'conv1',
          'sent_at': '${old.millisecondsSinceEpoch}',
        })!.stale,
        isTrue,
      );
    });

    test('gives the phone a stable UUID for each call', () {
      expect(nativeCallId('c1'), nativeCallId('c1'));
      expect(nativeCallId('c1'), isNot(nativeCallId('c2')));
      expect(nativeCallId('c1'), matches(RegExp(r'^[0-9a-f-]{36}$')));
    });
  });

  group('CallManager', () {
    test('connects a call answered while the app was closed', () async {
      ringer.answered = ring('c1');
      final c = start();
      await settle();
      expect(live.actions, isEmpty, reason: 'waits for the live connection');

      live.isConnected = true;
      await until(() => live.sent.isNotEmpty);
      expect(live.sent.single, {
        'type': 'call',
        'conv': 'conv1',
        'data': {'action': 'ready', 'call_id': 'c1'},
      });

      // The caller sends the call again.
      live.emit('call', offer('c1'));
      await until(() => ringer.ended.contains('c1'));
      final session = c.read(callManagerProvider)!;
      expect(session.callId, 'c1');
      expect(
        live.actions,
        isNot(contains('ringing')),
        reason: 'already answered',
      );
      expect(ringer.ended, contains('c1'));
    });

    test('answering on the call screen answers the ringing call', () async {
      live.isConnected = true;
      final c = start();
      live.emit('call', offer('c2'));
      await until(() => live.actions.contains('ringing'));
      expect(c.read(callManagerProvider)!.phase, CallPhase.incoming);
      expect(live.actions, ['ringing']);

      ringer.choices.add((choice: RingChoice.answer, ring: ring('c2')));
      await until(() => ringer.ended.contains('c2'));
      expect(c.read(callManagerProvider)!.phase, isNot(CallPhase.incoming));
      expect(ringer.ended, contains('c2'));
      expect(live.actions, isNot(contains('ready')));
    });

    test('declining on the call screen tells the caller', () async {
      live.isConnected = true;
      final c = start();
      live.emit('call', offer('c3'));
      await until(() => live.actions.contains('ringing'));

      ringer.choices.add((choice: RingChoice.decline, ring: ring('c3')));
      await until(() => live.actions.contains('decline'));
      expect(live.actions, ['ringing', 'decline']);
      expect(c.read(callManagerProvider)!.phase, CallPhase.ended);
      expect(ringer.ended, contains('c3'));
    });
  });

  test('an incoming video call offers voice or video', () async {
    final c = start();
    live.emit('call', {...offer('v1'), 'video': true});
    await until(() => c.read(callManagerProvider) != null);
    final session = c.read(callManagerProvider)!;
    expect(session.peerCamera, isTrue);
    expect(session.video, isTrue);
  });

  group('CallSession', () {
    CallSession outgoing(TestRealtime live) => CallSession(
      live: live,
      conversationId: 'conv1',
      callId: 'c9',
      peerName: 'Sita',
      outgoing: true,
      iceServers: const [],
      onFinished: (_, _) {},
    );

    test('hanging up before an answer cancels, so the phone stops ringing', () {
      final session = outgoing(live)..hangUp();
      expect(live.actions, ['cancel']);
      expect(session.phase, CallPhase.ended);
    });

    test('hanging up an answered call ends it', () {
      final session = outgoing(live)..phase = CallPhase.active;
      session.hangUp();
      expect(live.actions, ['end']);
    });

    test('the other person turning their camera on and off shows', () async {
      final session = outgoing(live)..phase = CallPhase.active;
      expect(session.peerCamera, isFalse);
      await session.handle({
        'action': 'camera',
        'call_id': 'c9',
        'camera': true,
      });
      expect(session.peerCamera, isTrue);
      await session.handle({
        'action': 'camera',
        'call_id': 'c9',
        'camera': false,
      });
      expect(session.peerCamera, isFalse);
    });

    test('a video call is logged as one', () {
      ChatCall? logged;
      CallSession(
        live: live,
        conversationId: 'conv1',
        callId: 'c8',
        peerName: 'Sita',
        outgoing: true,
        video: true,
        iceServers: const [],
        onFinished: (_, call) => logged = call,
      ).hangUp();
      expect(logged?.video, isTrue);
    });
  });
}
