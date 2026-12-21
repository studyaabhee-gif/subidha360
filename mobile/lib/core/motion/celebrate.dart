import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../extensions/context_extensions.dart';
import '../theme/app_theme.dart';
import 'motion.dart';

/// What a success moment shows.
enum SuccessKind {
  /// A tick drawing itself: done.
  tick,

  /// A coin dropping into a padlock: money is held safely.
  lock,
}

/// Shows a short success moment over the screen, then removes itself. It
/// never blocks: taps go straight through to the page.
void showSuccess(
  BuildContext context, {
  required String message,
  SuccessKind kind = SuccessKind.tick,
}) {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => _SuccessMoment(
      message: message,
      kind: kind,
      onDone: () {
        if (entry.mounted) entry.remove();
      },
    ),
  );
  overlay.insert(entry);
}

/// Bursts confetti in the brand colours over the screen.
void celebrate(BuildContext context) {
  if (Motion.reduced(context)) return;
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => _Confetti(
      onDone: () {
        if (entry.mounted) entry.remove();
      },
    ),
  );
  overlay.insert(entry);
}

class _SuccessMoment extends StatefulWidget {
  const _SuccessMoment({
    required this.message,
    required this.kind,
    required this.onDone,
  });

  final String message;
  final SuccessKind kind;
  final VoidCallback onDone;

  @override
  State<_SuccessMoment> createState() => _SuccessMomentState();
}

class _SuccessMomentState extends State<_SuccessMoment>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1900),
  );

  @override
  void initState() {
    super.initState();
    _controller.forward().whenComplete(widget.onDone);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final t = _controller.value;
          // In over 15%, hold, out over the last 15%.
          final opacity = t < 0.15
              ? t / 0.15
              : t > 0.85
              ? (1 - t) / 0.15
              : 1.0;
          final scale =
              0.85 +
              0.15 * Curves.easeOutBack.transform((t / 0.2).clamp(0.0, 1.0));
          final draw = Curves.easeOutCubic.transform(
            ((t - 0.08) / 0.4).clamp(0.0, 1.0),
          );
          return Opacity(
            opacity: opacity,
            child: Center(
              child: Transform.scale(
                scale: scale,
                child: Material(
                  color: colors.surface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppTheme.radiusLg),
                    side: BorderSide(color: context.palette.line),
                  ),
                  child: Container(
                    width: 220,
                    padding: const EdgeInsets.fromLTRB(20, 26, 20, 22),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox.square(
                          dimension: 84,
                          child: CustomPaint(
                            painter: widget.kind == SuccessKind.tick
                                ? _TickPainter(draw, const Color(0xFF12A150))
                                : _LockPainter(draw, colors.primary),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          widget.message,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.titleMedium,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// A circle that fills, then a tick drawn stroke by stroke.
class _TickPainter extends CustomPainter {
  _TickPainter(this.t, this.color);

  final double t;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    final ring = (t / 0.5).clamp(0.0, 1.0);
    final tick = ((t - 0.4) / 0.6).clamp(0.0, 1.0);
    canvas.drawCircle(
      c,
      r * (0.6 + 0.4 * ring),
      Paint()..color = color.withValues(alpha: 0.14 * ring),
    );
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: r * 0.78),
      -math.pi / 2,
      2 * math.pi * ring,
      false,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round,
    );
    if (tick == 0) return;
    final a = Offset(c.dx - r * 0.34, c.dy + r * 0.02);
    final b = Offset(c.dx - r * 0.08, c.dy + r * 0.28);
    final e = Offset(c.dx + r * 0.38, c.dy - r * 0.26);
    final first = (tick / 0.4).clamp(0.0, 1.0);
    final second = ((tick - 0.4) / 0.6).clamp(0.0, 1.0);
    final path = Path()
      ..moveTo(a.dx, a.dy)
      ..lineTo(a.dx + (b.dx - a.dx) * first, a.dy + (b.dy - a.dy) * first);
    if (second > 0) {
      path.lineTo(b.dx + (e.dx - b.dx) * second, b.dy + (e.dy - b.dy) * second);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_TickPainter old) => old.t != t;
}

/// A gold coin falling into a padlock, which then clicks shut.
class _LockPainter extends CustomPainter {
  _LockPainter(this.t, this.color);

  final double t;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final drop = (t / 0.6).clamp(0.0, 1.0);
    final shut = ((t - 0.6) / 0.4).clamp(0.0, 1.0);

    canvas.drawCircle(
      Offset(w / 2, h / 2),
      w / 2,
      Paint()..color = color.withValues(alpha: 0.1),
    );

    // The shackle lifts while open and drops as it shuts.
    final shackleLift = (1 - shut) * h * 0.08;
    final shackle = Path()
      ..moveTo(w * 0.34, h * 0.5)
      ..lineTo(w * 0.34, h * 0.36 - shackleLift)
      ..arcToPoint(
        Offset(w * 0.66, h * 0.36 - shackleLift),
        radius: Radius.circular(w * 0.16),
      )
      ..lineTo(w * 0.66, h * (0.44 - 0.08 * (1 - shut)) - shackleLift);
    canvas.drawPath(
      shackle,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.07
        ..strokeCap = StrokeCap.round,
    );

    // The coin, drawn behind the body so it disappears into the lock.
    final coinY = h * (0.02 + 0.6 * Curves.easeIn.transform(drop));
    if (drop < 1) {
      final coin = Offset(w / 2, coinY);
      canvas.drawCircle(
        coin,
        w * 0.11,
        Paint()..color = const Color(0xFFFFB81C),
      );
      canvas.drawCircle(
        coin,
        w * 0.07,
        Paint()
          ..color = const Color(0xFFB37A00)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }

    final body = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.24, h * 0.48, w * 0.52, h * 0.38),
      Radius.circular(w * 0.08),
    );
    canvas.drawRRect(body, Paint()..color = color);
    // The keyhole, which glows gold once the coin is in.
    canvas.drawCircle(
      Offset(w / 2, h * 0.64),
      w * 0.05,
      Paint()..color = Color.lerp(Colors.white, const Color(0xFFFFB81C), shut)!,
    );
    canvas.drawRect(
      Rect.fromLTWH(w * 0.48, h * 0.66, w * 0.04, h * 0.1),
      Paint()..color = Color.lerp(Colors.white, const Color(0xFFFFB81C), shut)!,
    );
  }

  @override
  bool shouldRepaint(_LockPainter old) => old.t != t;
}

class _Confetti extends StatefulWidget {
  const _Confetti({required this.onDone});

  final VoidCallback onDone;

  @override
  State<_Confetti> createState() => _ConfettiState();
}

class _ConfettiState extends State<_Confetti>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  );
  // A fixed seed: the same pleasant burst every time.
  final _pieces = _Piece.burst(math.Random(360), 90);

  @override
  void initState() {
    super.initState();
    _controller.forward().whenComplete(widget.onDone);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (_, _) => CustomPaint(
          size: Size.infinite,
          painter: _ConfettiPainter(_pieces, _controller.value),
        ),
      ),
    );
  }
}

class _Piece {
  _Piece(
    this.x,
    this.vx,
    this.vy,
    this.spin,
    this.color,
    this.size,
    this.round,
  );

  final double x;
  final double vx;
  final double vy;
  final double spin;
  final Color color;
  final double size;
  final bool round;

  // The logo kit's teal and blue, with a little gold for warmth.
  static const _colors = [
    Color(0xFF11938F),
    Color(0xFF1C61A6),
    Color(0xFF3CC8C0),
    Color(0xFF5A9CEB),
    Color(0xFFFFC857),
  ];

  static List<_Piece> burst(math.Random r, int count) => [
    for (var i = 0; i < count; i++)
      _Piece(
        0.3 + r.nextDouble() * 0.4,
        (r.nextDouble() - 0.5) * 1.1,
        -(0.9 + r.nextDouble() * 0.9),
        (r.nextDouble() - 0.5) * 18,
        _colors[i % _colors.length],
        5 + r.nextDouble() * 6,
        r.nextBool(),
      ),
  ];
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.pieces, this.t);

  final List<_Piece> pieces;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    const gravity = 2.4;
    final fade = t > 0.75 ? (1 - t) / 0.25 : 1.0;
    for (final p in pieces) {
      // Thrown up from the lower middle, then falling under gravity.
      final x = (p.x + p.vx * t) * size.width;
      final y = size.height * (0.62 + p.vy * t + gravity * t * t * 0.5);
      final paint = Paint()..color = p.color.withValues(alpha: fade);
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(p.spin * t);
      if (p.round) {
        canvas.drawCircle(Offset.zero, p.size / 2, paint);
      } else {
        canvas.drawRect(
          Rect.fromCenter(
            center: Offset.zero,
            width: p.size,
            height: p.size * 0.45,
          ),
          paint,
        );
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => old.t != t;
}
