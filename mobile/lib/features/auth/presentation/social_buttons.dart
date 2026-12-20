import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../core/l10n/tr.dart';
import '../../../core/theme/app_theme.dart';
import '../data/auth_repository.dart';
import '../providers/auth_controller.dart';
import 'google_button/google_button.dart';

/// Sign in with Apple works on iPhones, iPads and Macs.
bool get appleAvailable =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.macOS);

Future<void>? _googleReady;

/// Sets Google sign-in up once per app run. The website signs in with the web
/// client ID; the phone apps ask for an ID token meant for it.
Future<void> _initGoogle(String clientId) => _googleReady ??= GoogleSignIn
    .instance
    .initialize(
      clientId: kIsWeb ? clientId : null,
      serverClientId: kIsWeb ? null : clientId,
    );

/// "Continue with Google" and "Continue with Apple", when the server accepts
/// them. A first-time account then asks for the phone number once.
class SocialButtons extends ConsumerStatefulWidget {
  const SocialButtons({super.key});

  @override
  ConsumerState<SocialButtons> createState() => _SocialButtonsState();
}

class _SocialButtonsState extends ConsumerState<SocialButtons> {
  StreamSubscription<GoogleSignInAuthenticationEvent>? _events;
  var _googleStarted = false;
  var _googleReadyHere = false;
  var _busy = false;

  @override
  void dispose() {
    _events?.cancel();
    super.dispose();
  }

  Future<void> _setUpGoogle(String clientId) async {
    if (_googleStarted) return;
    _googleStarted = true;
    try {
      await _initGoogle(clientId);
    } on Object {
      return;
    }
    if (!mounted) return;
    _events = GoogleSignIn.instance.authenticationEvents.listen((event) {
      if (event is GoogleSignInAuthenticationEventSignIn) {
        final token = event.user.authentication.idToken;
        if (token != null) _finish('google', token);
      }
    }, onError: (Object _) {});
    setState(() => _googleReadyHere = true);
  }

  Future<void> _finish(String provider, String idToken) async {
    if (!mounted) return;
    setState(() => _busy = true);
    try {
      final signedIn = await ref
          .read(authControllerProvider.notifier)
          .socialSignIn(provider, idToken);
      // Signed in: the router moves on by itself. Otherwise the phone
      // screen shows what is left to do.
      if (!signedIn && mounted) {
        context.showMessage(tr('Now confirm your mobile number'));
      }
    } catch (error) {
      if (mounted) context.showError(error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _google() async {
    try {
      // The account arrives on the event stream.
      await GoogleSignIn.instance.authenticate();
    } on GoogleSignInException catch (error) {
      if (error.code == GoogleSignInExceptionCode.canceled) return;
      if (mounted) context.showMessage(tr('Google sign-in did not work'));
    }
  }

  Future<void> _apple() async {
    try {
      final credential = await SignInWithApple.getAppleIDCredential(
        scopes: [AppleIDAuthorizationScopes.email],
      );
      final token = credential.identityToken;
      if (token != null) await _finish('apple', token);
    } on SignInWithAppleAuthorizationException catch (error) {
      if (error.code == AuthorizationErrorCode.canceled) return;
      if (mounted) context.showMessage(tr('Apple sign-in did not work'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final config = ref.watch(socialConfigProvider).value;
    if (config == null) return const SizedBox.shrink();
    final google = config.google && config.googleClientId.isNotEmpty;
    final apple = config.apple && appleAvailable;
    if (!google && !apple) return const SizedBox.shrink();
    if (google) _setUpGoogle(config.googleClientId);

    final buttons = <Widget>[
      if (google && _googleReadyHere)
        if (GoogleSignIn.instance.supportsAuthenticate())
          OutlinedButton.icon(
            onPressed: _busy ? null : _google,
            icon: const _GoogleMark(),
            label: Text(tr('Continue with Google')),
          )
        else
          Center(child: googleWebButton()),
      if (apple)
        OutlinedButton.icon(
          onPressed: _busy ? null : _apple,
          icon: const Icon(Icons.apple_rounded),
          label: Text(tr('Continue with Apple')),
        ),
    ];
    if (buttons.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Expanded(child: Divider()),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppTheme.gapMd),
              child: Text(
                tr('or'),
                style: context.text.bodySmall!.copyWith(
                  color: context.palette.muted,
                ),
              ),
            ),
            const Expanded(child: Divider()),
          ],
        ),
        const SizedBox(height: AppTheme.gapMd),
        for (var i = 0; i < buttons.length; i++) ...[
          if (i > 0) const SizedBox(height: AppTheme.gapSm),
          buttons[i],
        ],
      ],
    );
  }
}

/// A plain "G", since the app ships no Google artwork.
class _GoogleMark extends StatelessWidget {
  const _GoogleMark();

  @override
  Widget build(BuildContext context) {
    return Text(
      'G',
      style: context.text.titleMedium!.copyWith(
        fontWeight: FontWeight.w700,
        color: context.colors.primary,
      ),
    );
  }
}

/// Shown on the phone screen while a Google or Apple account waits to be
/// linked to the number entered next.
class PendingLinkBanner extends ConsumerWidget {
  const PendingLinkBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final link = ref.watch(pendingLinkProvider);
    if (link == null) return const SizedBox.shrink();
    final name = link.provider == 'apple' ? 'Apple' : 'Google';
    final who = link.email.isEmpty ? name : '$name (${link.email})';
    return Padding(
      padding: const EdgeInsets.only(bottom: AppTheme.gapLg),
      child: Material(
        color: context.colors.primaryContainer,
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppTheme.gapLg,
            AppTheme.gapMd,
            AppTheme.gapXs,
            AppTheme.gapMd,
          ),
          child: Row(
            children: [
              Icon(Icons.link_rounded, color: context.colors.primary),
              const SizedBox(width: AppTheme.gapMd),
              Expanded(
                child: Text(
                  tr(
                    'One last step: confirm your mobile number to finish '
                    'signing in with {0}. You only do this once.',
                    [who],
                  ),
                  style: context.text.bodyMedium,
                ),
              ),
              IconButton(
                tooltip: tr('Cancel'),
                icon: const Icon(Icons.close_rounded),
                onPressed: () =>
                    ref.read(pendingLinkProvider.notifier).clear(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
