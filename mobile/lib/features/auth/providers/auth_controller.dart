import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/providers/role_provider.dart';
import '../data/auth_repository.dart';
import '../domain/user.dart';
import '../../notifications/push.dart';

part 'auth_controller.g.dart';

/// The signed-in user, or null when signed out.
@Riverpod(keepAlive: true)
class AuthController extends _$AuthController {
  @override
  Future<User?> build() async {
    final signal = ref.watch(sessionExpiredSignalProvider);
    void onExpired() => state = const AsyncData(null);
    signal.addListener(onExpired);
    ref.onDispose(() => signal.removeListener(onExpired));

    final tokens = await ref.watch(tokenStorageProvider).read();
    if (tokens == null) return null;
    try {
      return await ref.watch(authRepositoryProvider).me();
    } on ApiException catch (error) {
      if (error.status == 401) return null;
      rethrow;
    }
  }

  Future<void> verifyOtp(String phone, String code) async {
    final link = ref.read(pendingLinkProvider);
    try {
      final (user, tokens) = await ref
          .read(authRepositoryProvider)
          .verifyOtp(phone, code, linkToken: link?.token);
      await ref.read(tokenStorageProvider).save(tokens);
      ref.read(pendingLinkProvider.notifier).clear();
      state = AsyncData(user);
    } on ApiException catch (error) {
      // An expired link must not block signing in with the phone alone.
      if (error.code == 'link_expired') {
        ref.read(pendingLinkProvider.notifier).clear();
      }
      rethrow;
    }
  }

  /// Signs in with a Google or Apple ID token. Returns false when this
  /// account is new here: the person then confirms a phone number once, and
  /// [pendingLinkProvider] holds what to link.
  Future<bool> socialSignIn(String provider, String idToken) async {
    final out = await ref
        .read(authRepositoryProvider)
        .socialSignIn(provider, idToken);
    if (out.user != null && out.tokens != null) {
      await ref.read(tokenStorageProvider).save(out.tokens!);
      ref.read(pendingLinkProvider.notifier).clear();
      state = AsyncData(out.user);
      return true;
    }
    ref
        .read(pendingLinkProvider.notifier)
        .set(PendingLink(provider, out.linkToken, out.email));
    return false;
  }

  Future<void> unlinkSocial(String provider) async {
    await ref.read(authRepositoryProvider).unlinkSocial(provider);
    final user = state.value;
    if (user != null) {
      state = AsyncData(
        user.copyWith(
          socialLogins: [
            for (final l in user.socialLogins)
              if (l.provider != provider) l,
          ],
        ),
      );
    }
  }

  void setUser(User user) => state = AsyncData(user);

  Future<void> logout() async {
    final storage = ref.read(tokenStorageProvider);
    final tokens = await storage.read();
    if (tokens != null) {
      // Unlinks this phone first, while the session still works.
      await ref.read(pushDeviceProvider).unlink();
      try {
        await ref.read(authRepositoryProvider).logout(tokens.refresh);
      } on ApiException {
        // Signing out on this device must still work when offline.
      }
    }
    await storage.clear();
    await ref.read(activeRoleProvider.notifier).set(UiRole.seeker);
    state = const AsyncData(null);
  }
}

/// A Google or Apple account waiting to be linked to the phone number the
/// person confirms next.
class PendingLink {
  const PendingLink(this.provider, this.token, this.email);

  final String provider;
  final String token;
  final String email;
}

class PendingLinkNotifier extends Notifier<PendingLink?> {
  @override
  PendingLink? build() => null;

  void set(PendingLink link) => state = link;

  void clear() => state = null;
}

final pendingLinkProvider = NotifierProvider<PendingLinkNotifier, PendingLink?>(
  PendingLinkNotifier.new,
);
