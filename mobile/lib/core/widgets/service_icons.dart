import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../motion/motion.dart';

/// Each service's own colour, used on its icon, header and chips, so people
/// learn to spot plumbing teal or electrical amber at a glance.
Color serviceAccent(int categoryId) => switch (categoryId) {
  1 => const Color(0xFF0E8FA0), // plumbing: water teal
  2 => const Color(0xFFD98A00), // electrical: amber
  3 => const Color(0xFF15924A), // cleaning: fresh green
  4 => const Color(0xFF9A5B26), // carpentry: wood brown
  5 => const Color(0xFFC0397F), // painting: paint pink
  6 => const Color(0xFF4F5BD5), // appliances: indigo
  7 => const Color(0xFF1A6FE0), // computer and Wi-Fi: signal blue
  8 => const Color(0xFFCF4A12), // pest control: warning orange
  _ => const Color(0xFF475467),
};

/// The soft background behind a service's icon, in light or dark mode.
Color serviceTint(BuildContext context, int categoryId) {
  final dark = Theme.of(context).brightness == Brightness.dark;
  return serviceAccent(categoryId).withValues(alpha: dark ? 0.22 : 0.12);
}

/// Plays every [ServiceGlyph] inside it when the pointer enters or presses
/// anywhere on [child], so hovering a whole card plays its icon.
class GlyphHover extends StatefulWidget {
  const GlyphHover({required this.child, super.key});

  final Widget child;

  /// Changes each time the [GlyphHover] around [context] is hovered or
  /// pressed, or null when there is none. Icons listen to it to play.
  static ValueNotifier<int>? pulseOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_GlyphScope>()?.pulse;

  @override
  State<GlyphHover> createState() => _GlyphHoverState();
}

class _GlyphHoverState extends State<GlyphHover> {
  final _pulse = ValueNotifier(0);

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  void _fire() => _pulse.value++;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => _fire(),
      child: Listener(
        onPointerDown: (_) => _fire(),
        child: _GlyphScope(pulse: _pulse, child: widget.child),
      ),
    );
  }
}

class _GlyphScope extends InheritedWidget {
  const _GlyphScope({required this.pulse, required super.child});

  final ValueNotifier<int> pulse;

  @override
  bool updateShouldNotify(_GlyphScope old) => old.pulse != pulse;
}

/// A service's hand-drawn icon on a tinted tile. It plays a small animation
/// when hovered or tapped: the tap drips, the bolt flashes, the broom sweeps.
class ServiceGlyph extends StatefulWidget {
  const ServiceGlyph({
    required this.categoryId,
    this.size = 46,
    this.tile = true,
    super.key,
  });

  final int categoryId;
  final double size;

  /// Draws the tinted rounded tile behind the icon.
  final bool tile;

  @override
  State<ServiceGlyph> createState() => _ServiceGlyphState();
}

class _ServiceGlyphState extends State<ServiceGlyph>
    with SingleTickerProviderStateMixin {
  late final _play = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  ValueNotifier<int>? _pulse;

  void _start() {
    if (!mounted || Motion.reduced(context) || _play.isAnimating) return;
    _play.forward(from: 0);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final pulse = context
        .dependOnInheritedWidgetOfExactType<_GlyphScope>()
        ?.pulse;
    if (pulse == _pulse) return;
    _pulse?.removeListener(_start);
    _pulse = pulse?..addListener(_start);
  }

  @override
  void dispose() {
    _pulse?.removeListener(_start);
    _play.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final accent = serviceAccent(widget.categoryId);
    final glyph = AnimatedBuilder(
      animation: _play,
      builder: (_, _) => CustomPaint(
        size: Size.square(widget.size * (widget.tile ? 0.62 : 1)),
        painter: _GlyphPainter(widget.categoryId, accent, _play.value),
      ),
    );
    return MouseRegion(
      onEnter: (_) => _start(),
      child: Listener(
        onPointerDown: (_) => _start(),
        child: ExcludeSemantics(
          child: widget.tile
              ? Container(
                  width: widget.size,
                  height: widget.size,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: serviceTint(context, widget.categoryId),
                    borderRadius: BorderRadius.circular(widget.size * 0.3),
                  ),
                  child: glyph,
                )
              : glyph,
        ),
      ),
    );
  }
}

/// Draws on a 24 by 24 grid, scaled to the canvas. [t] runs 0 to 1 while the
/// icon plays, and is 0 at rest.
class _GlyphPainter extends CustomPainter {
  _GlyphPainter(this.id, this.color, this.t);

  final int id;
  final Color color;
  final double t;

  late final Paint _line = Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.9
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  late final Paint _fill = Paint()..color = color.withValues(alpha: 0.22);
  late final Paint _solid = Paint()..color = color;

  /// A 0 to 1 to 0 bump over the play.
  double get _bump => math.sin(t * math.pi);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24, size.height / 24);
    switch (id) {
      case 1:
        _tap(canvas);
      case 2:
        _bolt(canvas);
      case 3:
        _broom(canvas);
      case 4:
        _hammer(canvas);
      case 5:
        _roller(canvas);
      case 6:
        _washer(canvas);
      case 7:
        _laptop(canvas);
      case 8:
        _bug(canvas);
      default:
        _house(canvas);
    }
  }

  void _both(Canvas canvas, Path path) {
    canvas.drawPath(path, _fill);
    canvas.drawPath(path, _line);
  }

  void _tap(Canvas canvas) {
    // Handle, body and spout of a kitchen tap.
    canvas.drawLine(const Offset(9, 3.5), const Offset(9, 7.5), _line);
    canvas.drawLine(const Offset(6, 3.5), const Offset(12, 3.5), _line);
    final body = Path()
      ..addRRect(RRect.fromLTRBR(3, 7.5, 15.5, 12, const Radius.circular(2.2)));
    _both(canvas, body);
    final spout = Path()
      ..moveTo(15.5, 8.5)
      ..quadraticBezierTo(19.5, 8.5, 19.5, 12.5)
      ..lineTo(19.5, 14)
      ..lineTo(16.5, 14)
      ..lineTo(16.5, 12.5)
      ..quadraticBezierTo(16.5, 11, 15.5, 11)
      ..close();
    _both(canvas, spout);
    // A drop that grows, falls and fades while playing; one hangs at rest.
    final fall = Curves.easeIn.transform(t);
    final y = 16.6 + fall * 5.5;
    final drop = Path()
      ..moveTo(18, y - 2.1)
      ..quadraticBezierTo(19.6, y, 19.6, y + 0.7)
      ..arcToPoint(Offset(16.4, y + 0.7), radius: const Radius.circular(1.6))
      ..quadraticBezierTo(16.4, y, 18, y - 2.1)
      ..close();
    canvas.drawPath(
      drop,
      Paint()..color = color.withValues(alpha: 1 - fall * 0.9),
    );
  }

  void _bolt(Canvas canvas) {
    final bolt = Path()
      ..moveTo(13.5, 2)
      ..lineTo(4.5, 13.5)
      ..lineTo(11, 13.5)
      ..lineTo(9.5, 22)
      ..lineTo(19.5, 9.5)
      ..lineTo(13, 9.5)
      ..lineTo(14.5, 2)
      ..close();
    if (t > 0) {
      // A flash of light around the bolt.
      canvas.drawCircle(
        const Offset(12, 12),
        6 + 6 * _bump,
        Paint()..color = color.withValues(alpha: 0.25 * _bump),
      );
    }
    canvas.drawPath(
      bolt,
      Paint()..color = color.withValues(alpha: 0.22 + 0.6 * _bump),
    );
    canvas.drawPath(bolt, _line);
  }

  void _broom(Canvas canvas) {
    canvas.save();
    // Pivot near the top of the handle, swinging side to side.
    canvas.translate(16, 3);
    canvas.rotate(math.sin(t * math.pi * 2) * 0.22);
    canvas.translate(-16, -3);
    canvas.drawLine(const Offset(16.5, 2.5), const Offset(11, 12), _line);
    final head = Path()
      ..moveTo(7.5, 11.5)
      ..lineTo(14.5, 12.5)
      ..lineTo(14, 21)
      ..lineTo(4, 19.5)
      ..close();
    _both(canvas, head);
    canvas.drawLine(const Offset(7.5, 15), const Offset(7, 19.5), _line);
    canvas.drawLine(const Offset(11, 15.5), const Offset(10.8, 20.4), _line);
    canvas.restore();
    // Sparkles: a cleaned surface.
    _sparkle(canvas, Offset(19.5, 15 - 1.5 * _bump), 2.2 + _bump);
    _sparkle(canvas, const Offset(20.5, 20.5), 1.4);
  }

  void _sparkle(Canvas canvas, Offset c, double r) {
    final p = Path()
      ..moveTo(c.dx, c.dy - r)
      ..quadraticBezierTo(c.dx, c.dy, c.dx + r, c.dy)
      ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy + r)
      ..quadraticBezierTo(c.dx, c.dy, c.dx - r, c.dy)
      ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy - r)
      ..close();
    canvas.drawPath(p, _solid);
  }

  void _hammer(Canvas canvas) {
    canvas.save();
    // Raised back, then a quick strike forward.
    final swing = t < 0.5
        ? -0.35 * Curves.easeOut.transform(t * 2)
        : -0.35 + 0.5 * Curves.easeIn.transform((t - 0.5) * 2);
    canvas.translate(12, 21);
    canvas.rotate(-0.55 + (t > 0 ? swing : 0));
    canvas.translate(-12, -21);
    final handle = Path()
      ..addRRect(
        RRect.fromLTRBR(10.8, 8, 13.2, 21.5, const Radius.circular(1.2)),
      );
    _both(canvas, handle);
    final head = Path()
      ..moveTo(6, 4)
      ..lineTo(15.5, 4)
      ..quadraticBezierTo(19.5, 4, 19.5, 7.5)
      ..lineTo(15.5, 8.5)
      ..lineTo(6, 8.5)
      ..close();
    _both(canvas, head);
    canvas.restore();
    if (t > 0.55) {
      final a = ((t - 0.55) / 0.45).clamp(0.0, 1.0);
      final spark = Paint()
        ..color = color.withValues(alpha: 1 - a)
        ..strokeWidth = 1.5
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(Offset(4, 19 - 2 * a), Offset(2.5, 17.5 - 2 * a), spark);
      canvas.drawLine(Offset(4, 21.5), Offset(1.5, 21.5), spark);
    }
  }

  void _roller(Canvas canvas) {
    final shift = math.sin(t * math.pi * 2) * 1.6;
    canvas.save();
    canvas.translate(shift, 0);
    final roller = Path()
      ..addRRect(RRect.fromLTRBR(3, 3, 17, 8.5, const Radius.circular(2)));
    _both(canvas, roller);
    final arm = Path()
      ..moveTo(17, 5.7)
      ..lineTo(20.5, 5.7)
      ..lineTo(20.5, 11.5)
      ..lineTo(12, 11.5)
      ..lineTo(12, 14);
    canvas.drawPath(arm, _line);
    final grip = Path()
      ..addRRect(
        RRect.fromLTRBR(10.4, 14, 13.6, 21.5, const Radius.circular(1.4)),
      );
    _both(canvas, grip);
    canvas.restore();
    // A drip of paint under the roller.
    final drip = Path()
      ..moveTo(6, 8.5)
      ..lineTo(6, 10.5 + 2.5 * _bump)
      ..arcToPoint(
        Offset(8, 10.5 + 2.5 * _bump),
        radius: const Radius.circular(1),
        clockwise: false,
      )
      ..lineTo(8, 8.5)
      ..close();
    canvas.drawPath(drip, _solid);
  }

  void _washer(Canvas canvas) {
    final body = Path()
      ..addRRect(RRect.fromLTRBR(4, 2, 20, 22, const Radius.circular(2.5)));
    _both(canvas, body);
    canvas.drawLine(const Offset(4, 6.8), const Offset(20, 6.8), _line);
    canvas.drawCircle(const Offset(7.2, 4.4), 0.9, _solid);
    canvas.drawCircle(const Offset(10.2, 4.4), 0.9, _solid);
    const center = Offset(12, 14.4);
    canvas.drawCircle(
      center,
      5,
      Paint()..color = Colors.white.withValues(alpha: 0.5),
    );
    canvas.drawCircle(center, 5, _line);
    // The water inside turns with the drum.
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(t * math.pi * 2);
    final wave = Path()
      ..moveTo(-3.6, 0.6)
      ..quadraticBezierTo(-1.8, -1.2, 0, 0.6)
      ..quadraticBezierTo(1.8, 2.4, 3.6, 0.6)
      ..lineTo(3, 3)
      ..arcToPoint(const Offset(-3, 3), radius: const Radius.circular(3.9))
      ..close();
    canvas.drawPath(wave, Paint()..color = color.withValues(alpha: 0.55));
    canvas.restore();
  }

  void _laptop(Canvas canvas) {
    final screen = Path()
      ..addRRect(RRect.fromLTRBR(5, 4, 19, 15, const Radius.circular(1.8)));
    _both(canvas, screen);
    final base = Path()
      ..moveTo(2.5, 16.5)
      ..lineTo(21.5, 16.5)
      ..lineTo(20, 19.5)
      ..lineTo(4, 19.5)
      ..close();
    _both(canvas, base);
    // Wi-Fi waves that light up one after another.
    for (var i = 0; i < 3; i++) {
      final on = t == 0 ? 1.0 : ((t * 3 - i).clamp(0.0, 1.0));
      canvas.drawArc(
        Rect.fromCircle(center: const Offset(12, 13), radius: 1.6 + i * 1.9),
        -math.pi * 0.78,
        math.pi * 0.56,
        false,
        Paint()
          ..color = color.withValues(alpha: 0.35 + 0.65 * on)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..strokeCap = StrokeCap.round,
      );
    }
    canvas.drawCircle(const Offset(12, 12.6), 0.9, _solid);
  }

  void _bug(Canvas canvas) {
    final wiggle = math.sin(t * math.pi * 6) * 0.25 * (1 - t);
    // Legs, which scurry while playing.
    for (final side in [-1.0, 1.0]) {
      for (var i = 0; i < 3; i++) {
        final y = 11.5 + i * 3.2;
        final a = side * (0.35 + wiggle * (i.isEven ? 1 : -1));
        final from = Offset(12 + side * 3.5, y);
        final to = Offset(
          from.dx + side * 3.6 * math.cos(a),
          y + 3.6 * math.sin(a) * side - (i == 0 ? 1.2 : 0),
        );
        canvas.drawLine(from, to, _line);
      }
    }
    canvas.drawLine(const Offset(10.5, 5), const Offset(8.5, 2.5), _line);
    canvas.drawLine(const Offset(13.5, 5), const Offset(15.5, 2.5), _line);
    canvas.drawCircle(const Offset(12, 6.8), 2.6, _solid);
    final body = Path()
      ..addOval(
        Rect.fromCenter(center: const Offset(12, 14.6), width: 9, height: 12),
      );
    _both(canvas, body);
    canvas.drawLine(const Offset(12, 9), const Offset(12, 20.4), _line);
  }

  void _house(Canvas canvas) {
    final house = Path()
      ..moveTo(3.5, 11)
      ..lineTo(12, 3.5)
      ..lineTo(20.5, 11)
      ..lineTo(20.5, 20.5)
      ..lineTo(3.5, 20.5)
      ..close();
    _both(canvas, house);
    final door = Path()
      ..addRRect(RRect.fromLTRBR(10, 14, 14, 20.5, const Radius.circular(1)));
    canvas.drawPath(door, _solid);
  }

  @override
  bool shouldRepaint(_GlyphPainter old) =>
      old.t != t || old.id != id || old.color != color;
}
