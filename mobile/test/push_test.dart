import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:subidha360/core/providers/core_providers.dart';
import 'package:subidha360/core/storage/token_storage.dart';
import 'package:subidha360/features/auth/domain/user.dart';
import 'package:subidha360/features/auth/providers/auth_controller.dart';
import 'package:subidha360/features/notifications/push.dart';

import 'support/memory_token_storage.dart';

class FakePushClient implements PushClient {
  var permissionAsked = 0;
  var deleted = 0;
  String? current = 'token-1';
  final refresh = StreamController<String>.broadcast();
  final foregroundMessages = StreamController<PushMessage>.broadcast();
  final openedMessages = StreamController<PushMessage>.broadcast();

  @override
  Future<void> requestPermission() async => permissionAsked++;

  @override
  Future<String?> token() async => current;

  @override
  Stream<String> get tokenRefresh => refresh.stream;

  @override
  Stream<PushMessage> get foreground => foregroundMessages.stream;

  @override
  Stream<PushMessage> get opened => openedMessages.stream;

  @override
  Future<PushMessage?> initial() async => null;

  @override
  Future<void> deleteToken() async => deleted++;
}

/// Records each call and answers every one with success.
class RecordingServer implements HttpClientAdapter {
  /// Each call as "METHOD path body".
  final calls = <String>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    calls.add(
      [
        options.method,
        options.path,
        if (options.data != null) jsonEncode(options.data),
      ].join(' '),
    );
    return ResponseBody.fromString(
      jsonEncode({}),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

const _user = User(
  id: 'u1',
  phoneNumber: '9800000000',
  hasProviderProfile: false,
);

class SignedIn extends AuthController {
  @override
  Future<User?> build() async => _user;
}

class SignedOut extends AuthController {
  @override
  Future<User?> build() async => null;
}

Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 20));

/// Waits until [ok] holds, for up to five seconds, since a busy test run is slow.
Future<void> until(bool Function() ok) async {
  for (var i = 0; i < 500 && !ok(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}

void main() {
  group('pushRoute', () {
    test('a chat or call opens its conversation', () {
      expect(pushRoute({'group_key': 'chat:c1', 'job_id': 'j1'}), '/chats/c1');
      expect(pushRoute({'group_key': 'call:c2'}), '/chats/c2');
    });

    test('a job update opens the job', () {
      expect(pushRoute({'type': 'bid.received', 'job_id': 'j1'}), '/jobs/j1');
    });

    test('anything else opens the inbox', () {
      expect(pushRoute({'type': 'provider.verification'}), '/inbox');
      expect(pushRoute({'group_key': 'chat:'}), '/inbox');
    });
  });

  group('PushController', () {
    late FakePushClient client;
    late RecordingServer server;
    late SharedPreferences prefs;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      prefs = await SharedPreferences.getInstance();
      client = FakePushClient();
      server = RecordingServer();
    });

    ProviderContainer container(AuthController Function() auth) {
      final c = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          tokenStorageProvider.overrideWithValue(
            MemoryTokenStorage(const Tokens(access: 'a', refresh: 'r')),
          ),
          dioProvider.overrideWithValue(Dio()..httpClientAdapter = server),
          pushClientProvider.overrideWithValue(client),
          authControllerProvider.overrideWith(auth),
        ],
      );
      addTearDown(c.dispose);
      c.listen(pushControllerProvider, (_, _) {});
      return c;
    }

    test('registers the phone once someone is signed in', () async {
      final c = container(SignedIn.new);
      await c.read(authControllerProvider.future);
      await until(() => server.calls.isNotEmpty);

      expect(client.permissionAsked, 1);
      expect(server.calls, [
        'PUT /v1/me/devices {"token":"token-1","platform":"android"}',
      ]);
    });

    test('does nothing while signed out', () async {
      final c = container(SignedOut.new);
      await c.read(authControllerProvider.future);
      await settle();

      expect(client.permissionAsked, 0);
      expect(server.calls, isEmpty);
    });

    test('sends a replaced token to the server', () async {
      final c = container(SignedIn.new);
      await c.read(authControllerProvider.future);
      await until(() => server.calls.isNotEmpty);

      client.refresh.add('token-2');
      await until(() => server.calls.length > 1);

      expect(
        server.calls.last,
        'PUT /v1/me/devices {"token":"token-2","platform":"android"}',
      );
    });

    test('unlinks the phone on logout, then retires the token', () async {
      final c = container(SignedIn.new);
      await c.read(authControllerProvider.future);
      await until(() => server.calls.isNotEmpty);
      server.calls.clear();

      await c.read(authControllerProvider.notifier).logout();
      await until(() => client.deleted > 0);

      expect(server.calls.first, 'DELETE /v1/me/devices {"token":"token-1"}');
      expect(server.calls, contains(startsWith('POST /v1/auth/logout')));
      expect(client.deleted, 1);
    });

    test('stays off when this build has no push', () async {
      final c = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          dioProvider.overrideWithValue(Dio()..httpClientAdapter = server),
          authControllerProvider.overrideWith(SignedIn.new),
        ],
      );
      addTearDown(c.dispose);
      c.listen(pushControllerProvider, (_, _) {});
      await c.read(authControllerProvider.future);
      await settle();

      expect(server.calls, isEmpty);
    });
  });
}
