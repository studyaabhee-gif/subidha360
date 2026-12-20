import 'dart:async';

import 'package:dio/dio.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_callkit_incoming/entities/entities.dart';
import 'package:flutter_callkit_incoming/flutter_callkit_incoming.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../../core/l10n/tr.dart';
import '../../core/network/auth_interceptor.dart';
import '../../core/providers/core_providers.dart';
import '../../core/storage/token_storage.dart';

/// Rings an Android phone for a call while the app is closed or in the
/// background, on the phone's own incoming-call screen.
///
/// The server sends a data-only push when a call starts ("call.ring") and when
/// the caller gives up ("call.cancel"). They reach [pushInBackground] even when
/// the app is closed. Answering opens the app, which asks the caller to send
/// the call again over the live connection, since it missed it while closed.
/// Declining is sent straight to the server by [callEventInBackground].
///
/// iPhones get a plain notification instead: ringing them needs Apple's VoIP
/// push, which the server does not send.

/// How long a call rings. Matches the server's chat.RingFor.
const ringDuration = Duration(seconds: 45);

/// A call push or ringing call, as the phone knows it.
class Ring {
  const Ring({
    required this.callId,
    required this.convId,
    required this.caller,
    required this.sentAt,
    this.video = false,
  });

  /// Reads a push's data or a ringing call's extra. Null if it is not a call.
  static Ring? from(Map<dynamic, dynamic>? data) {
    final callId = data?['call_id'];
    final convId = data?['conv_id'];
    if (callId is! String || convId is! String) return null;
    if (callId.isEmpty || convId.isEmpty) return null;
    final sent = int.tryParse('${data?['sent_at']}');
    return Ring(
      callId: callId,
      convId: convId,
      caller: '${data?['caller'] ?? ''}',
      video: '${data?['video'] ?? ''}' == '1',
      sentAt: sent == null
          ? DateTime.now()
          : DateTime.fromMillisecondsSinceEpoch(sent),
    );
  }

  final String callId;
  final String convId;
  final String caller;
  final DateTime sentAt;

  /// A video call. The phone's call screen says so; answering there still
  /// starts with the camera off.
  final bool video;

  /// Too old to answer. Firebase already drops rings after [ringDuration]; the
  /// extra margin allows for a phone clock that is a little off.
  bool get stale => DateTime.now().difference(sentAt) > ringDuration * 2;

  Map<String, dynamic> get extra => {
    'call_id': callId,
    'conv_id': convId,
    'caller': caller,
    'sent_at': '${sentAt.millisecondsSinceEpoch}',
    if (video) 'video': '1',
  };
}

/// The phone's own call screen needs a UUID; the app's call IDs are not.
String nativeCallId(String callId) =>
    const Uuid().v5(Namespace.url.value, 'subidha360:call:$callId');

CallKitParams _params(Ring ring) => CallKitParams(
  id: nativeCallId(ring.callId),
  nameCaller: ring.caller.isEmpty ? tr('Someone') : ring.caller,
  appName: 'Subidha360',
  handle: ring.video ? tr('Subidha360 video call') : tr('Subidha360 call'),
  type: ring.video ? 1 : 0,
  duration: ringDuration.inMilliseconds,
  extra: ring.extra,
  missedCallNotification: NotificationParams(
    showNotification: true,
    isShowCallback: false,
    subtitle: tr('Missed call'),
  ),
  android: AndroidParams(
    isCustomNotification: true,
    isShowLogo: false,
    ringtonePath: 'system_ringtone_default',
    backgroundColor: '#173773',
    actionColor: '#0D647F',
    textColor: '#FFFFFF',
    incomingCallNotificationChannelName: tr('Incoming calls'),
    missedCallNotificationChannelName: tr('Missed calls'),
    isShowFullLockedScreen: true,
    textAccept: tr('Answer'),
    textDecline: tr('Decline'),
  ),
);

/// Handles pushes while the app is closed or in the background. Runs on its
/// own, without the app's providers.
@pragma('vm:entry-point')
Future<void> pushInBackground(RemoteMessage message) async {
  final type = message.data['type'];
  if (type != 'call.ring' && type != 'call.cancel') return;
  final ring = Ring.from(message.data);
  if (ring == null) return;
  await _useSavedLanguage();
  if (type == 'call.ring') {
    if (ring.stale) return;
    await FlutterCallkitIncoming.showCallkitIncoming(_params(ring));
    await _tellServer(ring, 'ringing');
  } else {
    await FlutterCallkitIncoming.endCall(nativeCallId(ring.callId));
    await FlutterCallkitIncoming.showMissCallNotification(_params(ring));
  }
}

/// Handles the phone's call screen while the app is closed: declining there
/// tells the caller at once rather than letting them ring until timeout.
@pragma('vm:entry-point')
Future<void> callEventInBackground(CallEvent event) async {
  if (event is! CallEventActionCallDecline) return;
  final ring = Ring.from(event.callKitParams.extra);
  if (ring != null) await _tellServer(ring, 'decline');
}

/// Registers the handlers above. Called once from main().
Future<void> startRinging() async {
  FirebaseMessaging.onBackgroundMessage(pushInBackground);
  await FlutterCallkitIncoming.onBackgroundMessage(callEventInBackground);
}

Future<void> _useSavedLanguage() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString('language');
    appLanguage = AppLanguage.values.firstWhere(
      (value) => value.code == saved,
      orElse: () => AppLanguage.english,
    );
  } catch (_) {
    // English, then.
  }
}

/// Sends a call signal without the live connection, which a closed app does
/// not have.
Future<void> _tellServer(Ring ring, String action) async {
  try {
    final dio = Dio(apiOptions())
      ..interceptors.add(
        AuthInterceptor(
          storage: const SecureTokenStorage(),
          plainDio: Dio(apiOptions()),
          onSessionExpired: () {},
        ),
      );
    await dio.post<void>(
      '/v1/chats/${ring.convId}/call',
      data: {'action': action, 'call_id': ring.callId},
    );
  } catch (error) {
    debugPrint('Call signal failed: $error');
  }
}

/// What the person did on the phone's call screen.
enum RingChoice { answer, decline }

typedef RingAction = ({RingChoice choice, Ring ring});

/// The phone's own call screen, as the open app uses it. Tests stand in.
abstract interface class NativeRinger {
  /// Answers and declines from the phone's call screen.
  Stream<RingAction> get actions;

  /// A call answered on the call screen while the app was closed, which the
  /// app has not connected yet.
  Future<Ring?> answeredWhileClosed();

  /// Takes the phone's call screen away, once the app has the call.
  Future<void> end(String callId);
}

class CallkitRinger implements NativeRinger {
  @override
  Stream<RingAction> get actions => FlutterCallkitIncoming.onEvent
      .map<RingAction?>((event) {
        final (choice, params) = switch (event) {
          CallEventActionCallAccept(:final callKitParams) => (
            RingChoice.answer,
            callKitParams,
          ),
          CallEventActionCallDecline(:final callKitParams) => (
            RingChoice.decline,
            callKitParams,
          ),
          _ => (null, null),
        };
        final ring = Ring.from(params?.extra);
        if (choice == null || ring == null) return null;
        return (choice: choice, ring: ring);
      })
      .where((action) => action != null)
      .cast<RingAction>();

  @override
  Future<Ring?> answeredWhileClosed() async {
    try {
      for (final call in await FlutterCallkitIncoming.activeCalls()) {
        final ring = Ring.from(call.extra);
        if (call.isAccepted && ring != null && !ring.stale) return ring;
      }
    } catch (error) {
      debugPrint('Reading answered calls failed: $error');
    }
    return null;
  }

  @override
  Future<void> end(String callId) async {
    try {
      await FlutterCallkitIncoming.endCall(nativeCallId(callId));
    } catch (error) {
      debugPrint('Ending the call screen failed: $error');
    }
  }
}

/// Set in main() on Android phones with push. Null leaves calls to ring only
/// inside the open app.
final nativeRingerProvider = Provider<NativeRinger?>((ref) => null);
