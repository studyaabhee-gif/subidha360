import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Timings and switches shared by every animation, so the app moves with one
/// rhythm and calms down for people who ask their device for less motion.
abstract final class Motion {
  static const fast = Duration(milliseconds: 180);
  static const medium = Duration(milliseconds: 320);
  static const slow = Duration(milliseconds: 650);
  static const curve = Curves.easeOutCubic;

  /// Endless animations (shimmer, drifting pattern, pulses). Tests turn this
  /// off, since a test that waits for the screen to settle would wait forever.
  static bool loops = true;

  /// Every animation. Tests turn this off, so screenshots show finished
  /// screens rather than a moment halfway through a fade.
  static bool enabled = true;

  /// True when the person turned animations off on their device.
  static bool reduced(BuildContext context) =>
      !enabled || (MediaQuery.maybeDisableAnimationsOf(context) ?? false);

  /// Whether endless animations should run here.
  static bool looping(BuildContext context) => loops && !reduced(context);
}

/// Fades and rises its child into place when first shown. In a scrolling list
/// each item is built as it scrolls into view, so this doubles as a scroll
/// reveal. [index] staggers items one after another.
class Reveal extends StatefulWidget {
  const Reveal({
    required this.child,
    this.index = 0,
    this.offset = 22,
    this.delay = Duration.zero,
    super.key,
  });

  final Widget child;
  final int index;
  final double offset;
  final Duration delay;

  @override
  State<Reveal> createState() => _RevealState();
}

class _RevealState extends State<Reveal> with SingleTickerProviderStateMixin {
  AnimationController? _controller;
  late Animation<double> _progress;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_controller != null) return;
    // The wait is part of the animation rather than a timer, so nothing is
    // left running if the screen closes first.
    final wait =
        widget.delay + Duration(milliseconds: 70 * widget.index.clamp(0, 8));
    final total = wait + Motion.slow;
    final controller = AnimationController(vsync: this, duration: total);
    _controller = controller;
    _progress = CurvedAnimation(
      parent: controller,
      curve: Interval(
        wait.inMicroseconds / total.inMicroseconds,
        1,
        curve: Motion.curve,
      ),
    );
    if (Motion.reduced(context)) {
      controller.value = 1;
    } else {
      controller.forward();
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _progress,
      child: widget.child,
      builder: (_, child) {
        final t = _progress.value;
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, (1 - t) * widget.offset),
            child: child,
          ),
        );
      },
    );
  }
}

/// Dips its child slightly while pressed, so taps feel physical.
class PressScale extends StatefulWidget {
  const PressScale({required this.child, this.scale = 0.97, super.key});

  final Widget child;
  final double scale;

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  var _down = false;

  void _set(bool down) {
    if (_down != down) setState(() => _down = down);
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: (_) => _set(true),
      onPointerUp: (_) => _set(false),
      onPointerCancel: (_) => _set(false),
      child: AnimatedScale(
        scale: _down && !Motion.reduced(context) ? widget.scale : 1,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}

/// A controller that repeats only where endless motion is welcome.
mixin LoopingTicker<T extends StatefulWidget> on State<T>, TickerProvider {
  late final AnimationController loop;

  Duration get period;
  bool get reverse => false;

  @override
  void initState() {
    super.initState();
    loop = AnimationController(vsync: this, duration: period);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (Motion.looping(context)) {
      if (!loop.isAnimating) loop.repeat(reverse: reverse);
    } else {
      loop.stop();
    }
  }

  @override
  void dispose() {
    loop.dispose();
    super.dispose();
  }
}

/// Rings that grow and fade around a child: something live, or calling.
class PulseRing extends StatefulWidget {
  const PulseRing({
    required this.child,
    required this.color,
    this.size = 56,
    this.rings = 2,
    this.spread = 1.9,
    super.key,
  });

  final Widget child;
  final Color color;
  final double size;
  final int rings;
  final double spread;

  @override
  State<PulseRing> createState() => _PulseRingState();
}

class _PulseRingState extends State<PulseRing>
    with SingleTickerProviderStateMixin, LoopingTicker {
  @override
  Duration get period => const Duration(milliseconds: 1800);

  @override
  Widget build(BuildContext context) {
    final box = widget.size * widget.spread;
    return SizedBox(
      width: box,
      height: box,
      child: Stack(
        alignment: Alignment.center,
        children: [
          AnimatedBuilder(
            animation: loop,
            builder: (_, _) => CustomPaint(
              size: Size.square(box),
              painter: _RingsPainter(
                loop.value,
                widget.color,
                widget.size / 2,
                box / 2,
                widget.rings,
                loop.isAnimating,
              ),
            ),
          ),
          widget.child,
        ],
      ),
    );
  }
}

class _RingsPainter extends CustomPainter {
  _RingsPainter(
    this.t,
    this.color,
    this.inner,
    this.outer,
    this.rings,
    this.live,
  );

  final double t;
  final Color color;
  final double inner;
  final double outer;
  final int rings;
  final bool live;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    if (!live) {
      // Still: one soft halo, so the shape reads the same without motion.
      canvas.drawCircle(
        center,
        inner + (outer - inner) * 0.35,
        Paint()..color = color.withValues(alpha: 0.18),
      );
      return;
    }
    for (var i = 0; i < rings; i++) {
      final p = (t + i / rings) % 1;
      canvas.drawCircle(
        center,
        inner + (outer - inner) * Curves.easeOut.transform(p),
        Paint()..color = color.withValues(alpha: 0.35 * (1 - p)),
      );
    }
  }

  @override
  bool shouldRepaint(_RingsPainter old) => old.t != t || old.live != live;
}

/// A band of light that sweeps across its child now and then, like light
/// catching a badge.
class ShineSweep extends StatefulWidget {
  const ShineSweep({
    required this.child,
    this.period = const Duration(milliseconds: 3200),
    super.key,
  });

  final Widget child;
  final Duration period;

  @override
  State<ShineSweep> createState() => _ShineSweepState();
}

class _ShineSweepState extends State<ShineSweep>
    with SingleTickerProviderStateMixin, LoopingTicker {
  @override
  Duration get period => widget.period;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: loop,
      child: widget.child,
      builder: (_, child) {
        // The sweep takes the first third of each period, then rests.
        final p = (loop.value * 3).clamp(0.0, 1.0);
        if (!loop.isAnimating || p >= 1) return child!;
        return ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (rect) => LinearGradient(
            begin: Alignment(-1 + p * 3 - 1, -0.4),
            end: Alignment(p * 3 - 1, 0.4),
            colors: [
              Colors.white.withValues(alpha: 0),
              Colors.white.withValues(alpha: 0.75),
              Colors.white.withValues(alpha: 0),
            ],
          ).createShader(rect),
          child: child,
        );
      },
    );
  }
}

/// Light that slides across placeholder shapes while a page loads.
class Shimmer extends StatefulWidget {
  const Shimmer({required this.child, super.key});

  final Widget child;

  @override
  State<Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<Shimmer>
    with SingleTickerProviderStateMixin, LoopingTicker {
  @override
  Duration get period => const Duration(milliseconds: 1400);

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return AnimatedBuilder(
      animation: loop,
      child: widget.child,
      builder: (_, child) {
        if (!loop.isAnimating) return child!;
        final x = loop.value * 3 - 1.5;
        return ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (rect) => LinearGradient(
            begin: Alignment(x - 0.6, -0.2),
            end: Alignment(x + 0.6, 0.2),
            colors: [
              Colors.transparent,
              (dark ? Colors.white : Colors.white).withValues(
                alpha: dark ? 0.08 : 0.6,
              ),
              Colors.transparent,
            ],
          ).createShader(rect),
          child: child,
        );
      },
    );
  }
}

/// Three dots bouncing one after another: someone is typing.
class TypingDots extends StatefulWidget {
  const TypingDots({required this.color, this.size = 7, super.key});

  final Color color;
  final double size;

  @override
  State<TypingDots> createState() => _TypingDotsState();
}

class _TypingDotsState extends State<TypingDots>
    with SingleTickerProviderStateMixin, LoopingTicker {
  @override
  Duration get period => const Duration(milliseconds: 1100);

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: loop,
      builder: (_, _) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < 3; i++)
            Padding(
              padding: EdgeInsets.symmetric(horizontal: widget.size * 0.25),
              child: Transform.translate(
                offset: Offset(
                  0,
                  -widget.size *
                      0.7 *
                      math.max(
                        0,
                        math.sin((loop.value - i * 0.15) * 2 * math.pi),
                      ),
                ),
                child: Container(
                  width: widget.size,
                  height: widget.size,
                  decoration: BoxDecoration(
                    color: widget.color.withValues(
                      alpha: loop.isAnimating ? 0.9 : 0.6,
                    ),
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A gentle up-and-down float, for illustrations.
class Bob extends StatefulWidget {
  const Bob({required this.child, this.height = 6, super.key});

  final Widget child;
  final double height;

  @override
  State<Bob> createState() => _BobState();
}

class _BobState extends State<Bob>
    with SingleTickerProviderStateMixin, LoopingTicker {
  @override
  Duration get period => const Duration(milliseconds: 2600);

  @override
  bool get reverse => true;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: loop,
      child: widget.child,
      builder: (_, child) => Transform.translate(
        offset: Offset(
          0,
          -widget.height * Curves.easeInOut.transform(loop.value),
        ),
        child: child,
      ),
    );
  }
}
