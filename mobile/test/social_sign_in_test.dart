import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:subidha360/core/network/api_exception.dart';
import 'package:subidha360/core/providers/core_providers.dart';
import 'package:subidha360/core/storage/token_storage.dart';
import 'package:subidha360/features/auth/data/auth_repository.dart';
import 'package:subidha360/features/auth/domain/user.dart';
import 'package:subidha360/features/auth/presentation/social_buttons.dart';
import 'package:subidha360/features/auth/providers/auth_controller.dart';

import 'support/memory_token_storage.dart';

class MockAuthRepo extends Mock implements AuthRepository {}

const asha = User(
  id: 'u1',
  phoneNumber: '+9779812345678',
  hasProviderProfile: false,
);
const tokens = Tokens(access: 'a', refresh: 'r');

void main() {
  late MockAuthRepo repo;
  late ProviderContainer container;

  setUp(() async {
    SharedPreferences.setMockInitialValues({'language': 'en'});
    final prefs = await SharedPreferences.getInstance();
    repo = MockAuthRepo();
    container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        tokenStorageProvider.overrideWithValue(MemoryTokenStorage()),
        authRepositoryProvider.overrideWithValue(repo),
      ],
    );
    addTearDown(container.dispose);
    await container.read(authControllerProvider.future);
  });

  test('reads the server settings and replies', () {
    final config = SocialConfig.fromJson({
      'google': true,
      'google_client_id': 'web.apps.googleusercontent.com',
      'apple': false,
    });
    expect(config.google, isTrue);
    expect(config.apple, isFalse);
    expect(config.googleClientId, 'web.apps.googleusercontent.com');
    expect(SocialConfig.fromJson({}).google, isFalse);

    final user = User.fromJson({
      'id': 'u1',
      'phone_number': '+9779812345678',
      'has_provider_profile': false,
      'social_logins': [
        {
          'provider': 'google',
          'email': 'asha@example.com',
          'linked_at': '2026-12-20T00:00:00Z',
        },
      ],
    });
    expect(user.socialLogins.single.provider, 'google');
    expect(user.socialLogins.single.email, 'asha@example.com');
  });

  test('a known account signs straight in', () async {
    when(
      () => repo.socialSignIn('google', 'id-token'),
    ).thenAnswer((_) async => const SocialOutcome(user: asha, tokens: tokens));
    final signedIn = await container
        .read(authControllerProvider.notifier)
        .socialSignIn('google', 'id-token');
    expect(signedIn, isTrue);
    expect(container.read(authControllerProvider).value, asha);
    expect(container.read(pendingLinkProvider), isNull);
  });

  test('a new account confirms a phone number once, then links', () async {
    when(() => repo.socialSignIn('apple', 'id-token')).thenAnswer(
      (_) async => const SocialOutcome(linkToken: 'link-1', email: 'a@b.c'),
    );
    final signedIn = await container
        .read(authControllerProvider.notifier)
        .socialSignIn('apple', 'id-token');
    expect(signedIn, isFalse);
    expect(container.read(authControllerProvider).value, isNull);
    final link = container.read(pendingLinkProvider)!;
    expect(
      (link.provider, link.token, link.email),
      ('apple', 'link-1', 'a@b.c'),
    );

    when(() => repo.verifyOtp('+9779812345678', '123456', linkToken: 'link-1'))
        .thenAnswer((_) async => (asha, tokens));
    await container
        .read(authControllerProvider.notifier)
        .verifyOtp('+9779812345678', '123456');
    expect(container.read(authControllerProvider).value, asha);
    expect(container.read(pendingLinkProvider), isNull);
  });

  test('an expired link is dropped so the phone alone still works', () async {
    container
        .read(pendingLinkProvider.notifier)
        .set(const PendingLink('google', 'old', ''));
    when(() => repo.verifyOtp(any(), any(), linkToken: 'old')).thenThrow(
      const ApiException(
        message: 'too long',
        code: 'link_expired',
        status: 400,
      ),
    );
    await expectLater(
      container
          .read(authControllerProvider.notifier)
          .verifyOtp('+9779812345678', '123456'),
      throwsA(isA<ApiException>()),
    );
    expect(container.read(pendingLinkProvider), isNull);
  });

  testWidgets('the phone screen says what is left to do', (tester) async {
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: Scaffold(body: PendingLinkBanner())),
      ),
    );
    expect(find.textContaining('One last step'), findsNothing);
    container
        .read(pendingLinkProvider.notifier)
        .set(const PendingLink('google', 't', 'asha@example.com'));
    await tester.pump();
    expect(find.textContaining('Google (asha@example.com)'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pump();
    expect(container.read(pendingLinkProvider), isNull);
  });
}
