import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/tr.dart';
import '../motion/effects.dart';
import '../motion/motion.dart';
import '../theme/app_theme.dart';
import 'photo.dart';
import 'ui.dart';

/// The night indigo of the brand, fading into the Himalayan sky of the intro
/// photo. The Android launch screen uses the same colour, so the hand-over
/// from it is seamless.
const introIndigo = Color(0xFF17366F);

/// Shows a short branded intro over the app each time it opens, while the
/// app signs in and loads underneath. Only in the phone apps: on the web the
/// landing page is the welcome.
///
/// It wraps the whole MaterialApp, so it lives through the app rebuilding
/// itself once the saved language has loaded.
class IntroGate extends StatefulWidget {
  const IntroGate({required this.child, super.key});

  final Widget child;

  /// How long the intro plays, once its photo is on screen.
  static const hold = Duration(seconds: 4);

  @override
  State<IntroGate> createState() => _IntroGateState();
}

class _IntroGateState extends State<IntroGate> {
  var _showing = !kIsWeb && Motion.enabled;
  var _leaving = false;
  Timer? _safety;

  @override
  void initState() {
    super.initState();
    // Should the photo never load, the app still opens.
    if (_showing) _safety = Timer(const Duration(seconds: 9), _leave);
  }

  void _leave() {
    _safety?.cancel();
    if (mounted && !_leaving) setState(() => _leaving = true);
  }

  @override
  void dispose() {
    _safety?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_showing) return widget.child;
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(
        fit: StackFit.expand,
        children: [
          widget.child,
          MediaQuery.fromView(
            view: View.of(context),
            child: Theme(
              data: AppTheme.light(),
              child: AnimatedOpacity(
                opacity: _leaving ? 0 : 1,
                duration: const Duration(milliseconds: 600),
                curve: Curves.easeOut,
                onEnd: () => setState(() => _showing = false),
                child: IgnorePointer(
                  ignoring: _leaving,
                  child: GestureDetector(
                    // A tap skips the rest of the intro.
                    onTap: _leave,
                    child: IntroScreen(onDone: _leave),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The intro itself: the Himalaya, the logo and what we do.
class IntroScreen extends StatefulWidget {
  const IntroScreen({this.onDone, super.key});

  /// Called when the intro has played through.
  final VoidCallback? onDone;

  @override
  State<IntroScreen> createState() => _IntroScreenState();
}

class _IntroScreenState extends State<IntroScreen>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: IntroGate.hold)
    ..addStatusListener((s) {
      if (s == AnimationStatus.completed) widget.onDone?.call();
    });
  var _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    // Start the clock only once the photo is decoded, so the whole intro
    // is seen even when the phone is slow to start.
    precacheImage(const AssetImage(Photos.himalaya), context).whenComplete(() {
      if (mounted) _c.forward();
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  /// A part of the timeline, eased, from 0 to 1.
  Animation<double> _part(
    double from,
    double to, [
    Curve curve = Curves.easeOutCubic,
  ]) => CurvedAnimation(
    parent: _c,
    curve: Interval(from, to, curve: curve),
  );

  @override
  Widget build(BuildContext context) {
    final logo = _part(0.0, 0.28, Curves.easeOutBack);
    final name = _part(0.14, 0.38);
    final line = _part(0.26, 0.5);
    final progress = _part(0.0, 1.0, Curves.easeInOut);
    final size = MediaQuery.sizeOf(context);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Material(
        color: introIndigo,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // The mountains fill the lower part of the screen; the sky above
            // them carries on into the brand blue.
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: size.height * 0.74,
              child: KenBurns(
                zoom: 0.12,
                child: Image.asset(
                  Photos.himalaya,
                  fit: BoxFit.cover,
                  // Machhapuchhre, the fishtail peak, sits right of centre.
                  alignment: const Alignment(0.38, 0.4),
                  semanticLabel: tr('The Himalaya above Pokhara'),
                ),
              ),
            ),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: [0, 0.3, 0.5, 1],
                  colors: [
                    introIndigo,
                    introIndigo,
                    Color(0x0017366F),
                    Color(0xCC3A1236),
                  ],
                ),
              ),
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32),
                child: Column(
                  children: [
                    SizedBox(height: size.height * 0.14),
                    ScaleTransition(
                      scale: Tween(begin: 0.6, end: 1.0).animate(logo),
                      child: FadeTransition(
                        opacity: logo,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(24),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x2E000000),
                                blurRadius: 40,
                                offset: Offset(0, 6),
                              ),
                            ],
                          ),
                          child: const BrandMark(size: 104),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    _Rise(
                      animation: name,
                      child: Text(
                        'Subidha360',
                        style: Theme.of(context).textTheme.headlineLarge!
                            .copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.5,
                            ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    _Rise(
                      animation: line,
                      child: Text(
                        tr('Trusted help for every home in Nepal'),
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.titleMedium!
                            .copyWith(
                              color: Colors.white.withValues(alpha: 0.9),
                              height: 1.4,
                            ),
                      ),
                    ),
                    const Spacer(),
                    _Rise(
                      animation: line,
                      child: Text(
                        tr('Plumbers, electricians, cleaners and more'),
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyMedium!.copyWith(
                          color: Colors.white.withValues(alpha: 0.85),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(2),
                      child: SizedBox(
                        width: 120,
                        height: 3,
                        child: AnimatedBuilder(
                          animation: progress,
                          builder: (_, _) => LinearProgressIndicator(
                            value: progress.value,
                            backgroundColor: Colors.white.withValues(
                              alpha: 0.25,
                            ),
                            color: const Color(0xFFFFB81C),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      tr('Made in Nepal'),
                      style: Theme.of(context).textTheme.labelMedium!.copyWith(
                        color: Colors.white.withValues(alpha: 0.75),
                        letterSpacing: 1.2,
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Fades in while rising a little.
class _Rise extends StatelessWidget {
  const _Rise({required this.animation, required this.child});

  final Animation<double> animation;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: animation,
      child: SlideTransition(
        position: Tween(
          begin: const Offset(0, 0.4),
          end: Offset.zero,
        ).animate(animation),
        child: child,
      ),
    );
  }
}
