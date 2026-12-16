import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/l10n/language.dart';
import 'core/motion/motion.dart';
import 'features/chat/presentation/call.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_mode.dart';
import 'core/widgets/intro_gate.dart';
import 'features/notifications/push.dart';

import 'core/l10n/tr.dart';

class App extends ConsumerWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final language = ref.watch(languageProvider);
    // Listens for incoming calls on any screen while signed in.
    ref.watch(callManagerProvider);
    // Registers this phone for push notifications while signed in.
    ref.watch(pushControllerProvider);
    return IntroGate(
      child: MaterialApp.router(
        // A new key rebuilds every screen in the chosen language.
        key: ValueKey(language),
        title: tr('Subidha360'),
        // Flutter marks development builds with a DEBUG ribbon. Release builds
        // never show it; hiding it here keeps test screenshots clean too.
        debugShowCheckedModeBanner: false,
        locale: Locale(language.code),
        supportedLocales: const [Locale('en'), Locale('ne')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        themeMode: ref.watch(themeModeProvider),
        routerConfig: ref.watch(routerProvider),
        // The rebuilt screens fade in, so a language switch feels smooth.
        builder: (context, child) => _FadeIn(child: child!),
      ),
    );
  }
}

class _FadeIn extends StatefulWidget {
  const _FadeIn({required this.child});

  final Widget child;

  @override
  State<_FadeIn> createState() => _FadeInState();
}

class _FadeInState extends State<_FadeIn> with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: Motion.medium,
  );
  var _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (Motion.reduced(context)) {
      _controller.value = 1;
    } else {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(opacity: _controller, child: widget.child);
  }
}
