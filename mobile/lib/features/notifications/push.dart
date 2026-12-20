import 'dart:async';

import 'package:dio/dio.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/extensions/context_extensions.dart';
import '../../core/l10n/tr.dart';
import '../../core/providers/core_providers.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/app_theme.dart';
import '../auth/providers/auth_controller.dart';
import '../chat/presentation/call.dart';
import '../chat/ringing.dart';
import '../home/data/account_api.dart';
import 'data/notification_repository.dart';

/// Push notifications, so job updates, messages and calls reach a phone even
/// while the app is closed.
///
/// The server sends them through Firebase to every device registered for the
/// signed-in person. This file registers the phone after sign-in, unlinks it
/// on sign-out, and opens the right screen when a notification is tapped.
/// Phones only: the website has its own inbox and live updates.

/// Starts Firebase, if this build has its settings
/// (docs/push-notifications.md). Returns null when push is not available, so
/// the app runs normally without it.
Future<PushClient?> startPush() async {
  if (kIsWeb) return null;
  final platform = defaultTargetPlatform;
  if (platform != TargetPlatform.android && platform != TargetPlatform.iOS) {
    return null;
  }
  try {
    await Firebase.initializeApp();
    // Calls ring on the phone's own call screen, even with the app closed.
    if (platform == TargetPlatform.android) await startRinging();
    return FirebasePushClient();
  } catch (error) {
    debugPrint('Push notifications are off: $error');
    return null;
  }
}

/// A notification as the app sees it.
class PushMessage {
  const PushMessage({this.title, this.body, this.data = const {}});

  factory PushMessage.from(RemoteMessage message) => PushMessage(
    title: message.notification?.title,
    body: message.notification?.body,
    data: {
      for (final entry in message.data.entries) entry.key: '${entry.value}',
    },
  );

  final String? title;
  final String? body;
  final Map<String, String> data;
}

/// The parts of Firebase Messaging the app uses, so tests can stand in.
abstract interface class PushClient {
  /// Shows the system prompt to allow notifications, where the phone has one.
  Future<void> requestPermission();

  /// This install's address for push, or null if there is none yet.
  Future<String?> token();

  /// New addresses, when Firebase replaces the old one.
  Stream<String> get tokenRefresh;

  /// Notifications that arrive while the app is open.
  Stream<PushMessage> get foreground;

  /// Notifications tapped while the app was in the background.
  Stream<PushMessage> get opened;

  /// The notification that started the app, if one did.
  Future<PushMessage?> initial();

  /// Retires this install's address, so nothing more is sent to it.
  Future<void> deleteToken();
}

// The server sends by FCM token (backend/internal/notify/fcm.go). Firebase now
// also offers registration by installation ID, but that is off by default and
// needs the server to send differently, so the token calls stay until then.
// ignore_for_file: deprecated_member_use
class FirebasePushClient implements PushClient {
  FirebaseMessaging get _messaging => FirebaseMessaging.instance;

  @override
  Future<void> requestPermission() => _messaging.requestPermission();

  @override
  Future<String?> token() => _messaging.getToken();

  @override
  Stream<String> get tokenRefresh => _messaging.onTokenRefresh;

  @override
  Stream<PushMessage> get foreground =>
      FirebaseMessaging.onMessage.map(PushMessage.from);

  @override
  Stream<PushMessage> get opened =>
      FirebaseMessaging.onMessageOpenedApp.map(PushMessage.from);

  @override
  Future<PushMessage?> initial() async {
    final message = await _messaging.getInitialMessage();
    return message == null ? null : PushMessage.from(message);
  }

  @override
  Future<void> deleteToken() => _messaging.deleteToken();
}

/// Set in main() when push is available. Null leaves push off.
final pushClientProvider = Provider<PushClient?>((ref) => null);

/// The screen a tapped notification opens.
/// Notices about a provider's identity, police report or selfie checks,
/// which all open the identity check screen.
const checkNotices = {
  'provider.verification',
  'provider.police',
  'provider.selfie',
};

/// Notices about something other than a job, and the screen each opens.
const screenNotices = {
  'provider.free': '/favorites',
  'repeat.paused': '/repeats',
};

String pushRoute(Map<String, String> data) {
  final group = data['group_key'] ?? '';
  for (final prefix in const ['chat:', 'call:']) {
    if (group.startsWith(prefix) && group.length > prefix.length) {
      return '/chats/${group.substring(prefix.length)}';
    }
  }
  if (checkNotices.contains(data['type'])) return '/provider/verify';
  final screen = screenNotices[data['type']];
  if (screen != null) return screen;
  final job = data['job_id'] ?? '';
  if (job.isNotEmpty) return '/jobs/$job';
  return '/inbox';
}

/// The server's link between this phone and the signed-in account. Kept apart
/// from [PushController] so sign-out can unlink the phone without depending
/// on the controller, which itself follows sign-in.
final pushDeviceProvider = Provider<PushDevice>(
  (ref) => PushDevice(ref.watch(dioProvider)),
);

class PushDevice {
  PushDevice(this._dio);

  final Dio _dio;

  /// The address the server has for this phone, once linked.
  String? _token;

  /// Links this phone to the signed-in account. Failures are only logged:
  /// the next start tries again, and the inbox still has everything.
  Future<void> link(String token) async {
    try {
      await _dio.put<void>(
        '/v1/me/devices',
        data: {
          'token': token,
          'platform': defaultTargetPlatform == TargetPlatform.iOS
              ? 'ios'
              : 'android',
        },
      );
      _token = token;
    } catch (error) {
      debugPrint('Push registration failed: $error');
    }
  }

  /// Unlinks this phone from the account. Called on sign-out while the
  /// session still works, so the next person on this phone does not get the
  /// last person's notifications.
  Future<void> unlink() async {
    final token = _token;
    _token = null;
    if (token == null) return;
    try {
      await _dio.delete<void>('/v1/me/devices', data: {'token': token});
    } catch (error) {
      // Retiring the token after sign-out stops delivery anyway.
      debugPrint('Push unregister failed: $error');
    }
  }

  void forget() => _token = null;
}

final pushControllerProvider = NotifierProvider<PushController, void>(
  PushController.new,
);

/// Registers this phone after sign-in, retires its token after sign-out, and
/// handles notifications. Watched by the app root, so it runs while the app
/// is open.
class PushController extends Notifier<void> {
  final _subscriptions = <StreamSubscription<Object?>>[];

  @override
  void build() {
    final client = ref.watch(pushClientProvider);
    ref.onDispose(() {
      for (final subscription in _subscriptions) {
        subscription.cancel();
      }
      _subscriptions.clear();
    });
    if (client == null) return;

    ref.listen(authControllerProvider, (previous, next) {
      final was = previous?.value;
      final now = next.value;
      if (now != null && was?.id != now.id) {
        unawaited(_register(client));
      } else if (was != null && now == null && next.hasValue) {
        unawaited(_retire(client));
      }
    }, fireImmediately: true);

    _subscriptions
      ..add(
        client.tokenRefresh.listen((token) {
          if (_signedIn) unawaited(_device.link(token));
        }),
      )
      ..add(client.foreground.listen(_arrived))
      ..add(client.opened.listen((message) => _open(message.data)));
    unawaited(_openInitial(client));
  }

  bool get _signedIn => ref.read(authControllerProvider).value != null;

  PushDevice get _device => ref.read(pushDeviceProvider);

  Future<void> _register(PushClient client) async {
    try {
      await client.requestPermission();
      final token = await client.token();
      if (token != null) await _device.link(token);
    } catch (error) {
      // Tried again on the next start. Until then the inbox still has it all.
      debugPrint('Push registration failed: $error');
    }
  }

  /// After any sign-out, including an expired session the server was not
  /// told about, retires the token so nothing more arrives on it.
  Future<void> _retire(PushClient client) async {
    _device.forget();
    try {
      await client.deleteToken();
    } catch (error) {
      debugPrint('Push token delete failed: $error');
    }
  }

  /// The phone shows nothing for a notification while the app is open, so
  /// the app shows it itself and updates the bell.
  void _arrived(PushMessage message) {
    final type = message.data['type'] ?? '';
    // With the app open, calls ring on screen through the live connection.
    if (type.startsWith('call.')) return;
    ref.invalidate(unreadCountProvider);
    ref.invalidate(inboxProvider);
    if (type == 'chat.call') return;
    final context = rootNavigatorKey.currentContext;
    final text = [
      message.title,
      message.body,
    ].whereType<String>().where((part) => part.isNotEmpty).join(': ');
    if (context == null || !context.mounted || text.isEmpty) return;
    context.showMessage(
      text,
      tone: Tone.info,
      action: SnackBarAction(
        label: tr('Open'),
        onPressed: () => _open(message.data),
      ),
    );
  }

  void _open(Map<String, String> data) {
    ref.read(routerProvider).push(pushRoute(data));
  }

  /// Opens what the notification that started the app was about, once the
  /// sign-in check has finished, so the page lands on top of home.
  Future<void> _openInitial(PushClient client) async {
    try {
      final message = await client.initial();
      if (message == null) return;
      await ref.read(authControllerProvider.future);
      await WidgetsBinding.instance.endOfFrame;
      if (!ref.mounted) return;
      _open(message.data);
    } catch (error) {
      debugPrint('Opening notification failed: $error');
    }
  }
}
