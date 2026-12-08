import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../motion/motion.dart';

/// Small drawn scenes for empty and error screens. Drawn in code rather than
/// shipped as pictures, so they cost nothing to download and follow dark mode.
enum Scene {
  toolbox,
  chat,
  search,
  offline,
  bell,
  receipt,
  saved,
  photos,
  shield,
  lost,
}

/// Picks the scene that fits an empty state's icon.
Scene sceneFor(IconData icon) {
  final name = _iconScenes[icon.codePoint];
  return name ?? Scene.toolbox;
}

final _iconScenes = <int, Scene>{
  Icons.cloud_off_rounded.codePoint: Scene.offline,
  Icons.wifi_off_rounded.codePoint: Scene.offline,
  Icons.search_off_rounded.codePoint: Scene.search,
  Icons.travel_explore_rounded.codePoint: Scene.search,
  Icons.person_search_outlined.codePoint: Scene.search,
  Icons.chat_bubble_outline_rounded.codePoint: Scene.chat,
  Icons.mark_chat_read_outlined.codePoint: Scene.chat,
  Icons.forum_outlined.codePoint: Scene.chat,
  Icons.notifications_none_rounded.codePoint: Scene.bell,
  Icons.receipt_long_rounded.codePoint: Scene.receipt,
  Icons.receipt_long_outlined.codePoint: Scene.receipt,
  Icons.history_rounded.codePoint: Scene.receipt,
  Icons.bookmark_border_rounded.codePoint: Scene.saved,
  Icons.photo_library_outlined.codePoint: Scene.photos,
  Icons.lock_outline_rounded.codePoint: Scene.shield,
  Icons.verified_user_outlined.codePoint: Scene.shield,
};

class Illustration extends StatelessWidget {
  const Illustration(this.scene, {this.size = 150, super.key});

  final Scene scene;
  final double size;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final ink = _Ink(
      main: theme.colorScheme.primary,
      soft: theme.colorScheme.primary.withValues(alpha: dark ? 0.22 : 0.1),
      paper: dark ? const Color(0xFF26324A) : Colors.white,
      line: dark ? const Color(0xFF8FA3C4) : const Color(0xFF2A3A55),
      gold: const Color(0xFFFFB81C),
      red: const Color(0xFFE0485A),
      shadow: Colors.black.withValues(alpha: dark ? 0.35 : 0.08),
    );
    return ExcludeSemantics(
      child: SizedBox(
        width: size,
        height: size * 0.8,
        child: Stack(
          children: [
            Positioned.fill(child: CustomPaint(painter: _BackdropPainter(ink))),
            Positioned.fill(
              child: Bob(
                child: CustomPaint(painter: _ScenePainter(scene, ink)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Ink {
  const _Ink({
    required this.main,
    required this.soft,
    required this.paper,
    required this.line,
    required this.gold,
    required this.red,
    required this.shadow,
  });

  final Color main;
  final Color soft;
  final Color paper;
  final Color line;
  final Color gold;
  final Color red;
  final Color shadow;
}

/// The soft round backdrop and ground shadow every scene sits on.
class _BackdropPainter extends CustomPainter {
  _BackdropPainter(this.ink);

  final _Ink ink;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 120;
    canvas.drawCircle(
      Offset(60 * s, 44 * s),
      40 * s,
      Paint()..color = ink.soft,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(60 * s, 88 * s),
        width: 64 * s,
        height: 8 * s,
      ),
      Paint()..color = ink.shadow,
    );
    // A few dots, like stars around the scene.
    final dot = Paint()..color = ink.main.withValues(alpha: 0.35);
    canvas.drawCircle(Offset(16 * s, 30 * s), 2.2 * s, dot);
    canvas.drawCircle(Offset(104 * s, 22 * s), 1.6 * s, dot);
    canvas.drawCircle(Offset(108 * s, 66 * s), 2.4 * s, dot);
  }

  @override
  bool shouldRepaint(_BackdropPainter old) => false;
}

class _ScenePainter extends CustomPainter {
  _ScenePainter(this.scene, this.ink);

  final Scene scene;
  final _Ink ink;

  late final Paint _stroke = Paint()
    ..color = ink.line
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.4
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  Paint _fill(Color c) => Paint()..color = c;

  void _shape(Canvas canvas, Path path, Color fill) {
    canvas.drawPath(path, _fill(fill));
    canvas.drawPath(path, _stroke);
  }

  void _sparkle(Canvas canvas, Offset c, double r, Color color) {
    final p = Path()
      ..moveTo(c.dx, c.dy - r)
      ..quadraticBezierTo(c.dx, c.dy, c.dx + r, c.dy)
      ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy + r)
      ..quadraticBezierTo(c.dx, c.dy, c.dx - r, c.dy)
      ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy - r);
    canvas.drawPath(p, _fill(color));
  }

  RRect _r(double l, double t, double r, double b, double radius) =>
      RRect.fromLTRBR(l, t, r, b, Radius.circular(radius));

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 120);
    switch (scene) {
      case Scene.toolbox:
        _toolbox(canvas);
      case Scene.chat:
        _chat(canvas);
      case Scene.search:
        _search(canvas);
      case Scene.offline:
        _offline(canvas);
      case Scene.bell:
        _bell(canvas);
      case Scene.receipt:
        _receipt(canvas);
      case Scene.saved:
        _saved(canvas);
      case Scene.photos:
        _photos(canvas);
      case Scene.shield:
        _shield(canvas);
      case Scene.lost:
        _lost(canvas);
    }
  }

  void _toolbox(Canvas canvas) {
    // A wrench leaning out of an open toolbox.
    canvas.save();
    canvas.translate(70, 40);
    canvas.rotate(0.5);
    _shape(canvas, Path()..addRRect(_r(-3.5, -26, 3.5, 6, 2)), ink.paper);
    _shape(
      canvas,
      Path()..addOval(Rect.fromCircle(center: const Offset(0, -28), radius: 8)),
      ink.paper,
    );
    canvas.drawRect(const Rect.fromLTRB(-2.5, -38, 2.5, -29), _fill(ink.soft));
    canvas.restore();
    _shape(
      canvas,
      Path()..addRRect(_r(42, 30, 78, 40, 4)),
      ink.main.withValues(alpha: 0.6),
    );
    _shape(canvas, Path()..addRRect(_r(30, 40, 90, 80, 6)), ink.main);
    canvas.drawRect(const Rect.fromLTRB(30, 52, 90, 56), _fill(ink.gold));
    _shape(canvas, Path()..addRRect(_r(54, 49, 66, 59, 2)), ink.paper);
    _sparkle(canvas, const Offset(24, 34), 5, ink.gold);
    _sparkle(canvas, const Offset(96, 36), 3.5, ink.main);
  }

  void _chat(Canvas canvas) {
    final back = Path()
      ..addRRect(_r(44, 20, 98, 52, 12))
      ..moveTo(86, 52)
      ..lineTo(92, 62)
      ..lineTo(76, 52);
    _shape(canvas, back, ink.main);
    final front = Path()
      ..addRRect(_r(22, 38, 78, 72, 12))
      ..moveTo(34, 72)
      ..lineTo(28, 82)
      ..lineTo(44, 72);
    _shape(canvas, front, ink.paper);
    for (var i = 0; i < 3; i++) {
      canvas.drawCircle(Offset(38 + i * 12.0, 55), 3.4, _fill(ink.main));
    }
    _sparkle(canvas, const Offset(102, 30), 4, ink.gold);
  }

  void _search(Canvas canvas) {
    // A little house, under a magnifying glass.
    final house = Path()
      ..moveTo(30, 54)
      ..lineTo(50, 36)
      ..lineTo(70, 54)
      ..lineTo(70, 78)
      ..lineTo(30, 78)
      ..close();
    _shape(canvas, house, ink.paper);
    canvas.drawRect(const Rect.fromLTRB(45, 62, 55, 78), _fill(ink.gold));
    canvas.drawLine(
      const Offset(80, 60),
      const Offset(96, 78),
      _stroke..strokeWidth = 7,
    );
    _stroke.strokeWidth = 2.4;
    canvas.drawLine(
      const Offset(80, 60),
      const Offset(96, 78),
      Paint()
        ..color = ink.main
        ..strokeWidth = 4.5
        ..strokeCap = StrokeCap.round,
    );
    _shape(
      canvas,
      Path()
        ..addOval(Rect.fromCircle(center: const Offset(70, 48), radius: 17)),
      ink.soft,
    );
    canvas.drawArc(
      Rect.fromCircle(center: const Offset(70, 48), radius: 11),
      math.pi * 1.1,
      0.9,
      false,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.8)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round,
    );
  }

  void _offline(Canvas canvas) {
    final cloud = Path()
      ..moveTo(34, 66)
      ..arcToPoint(const Offset(40, 46), radius: const Radius.circular(10))
      ..arcToPoint(const Offset(70, 36), radius: const Radius.circular(17))
      ..arcToPoint(const Offset(86, 66), radius: const Radius.circular(15))
      ..close();
    _shape(canvas, cloud, ink.paper);
    // An unplugged lead with a spark of nothing between the ends.
    canvas.drawLine(const Offset(42, 80), const Offset(54, 80), _stroke);
    _shape(canvas, Path()..addRRect(_r(54, 75, 62, 85, 2)), ink.main);
    _shape(canvas, Path()..addRRect(_r(70, 75, 78, 85, 2)), ink.main);
    canvas.drawLine(const Offset(78, 80), const Offset(90, 80), _stroke);
    canvas.drawLine(
      const Offset(48, 46),
      const Offset(72, 62),
      Paint()
        ..color = ink.red
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round,
    );
    _sparkle(canvas, const Offset(66, 71), 3, ink.gold);
  }

  void _bell(Canvas canvas) {
    final bell = Path()
      ..moveTo(40, 70)
      ..quadraticBezierTo(46, 64, 46, 50)
      ..quadraticBezierTo(46, 32, 60, 30)
      ..quadraticBezierTo(74, 32, 74, 50)
      ..quadraticBezierTo(74, 64, 80, 70)
      ..close();
    _shape(canvas, bell, ink.gold);
    _shape(
      canvas,
      Path()..addOval(Rect.fromCircle(center: const Offset(60, 75), radius: 5)),
      ink.paper,
    );
    _shape(
      canvas,
      Path()..addOval(Rect.fromCircle(center: const Offset(60, 27), radius: 3)),
      ink.paper,
    );
    // Little Z's: all quiet.
    final z = Paint()
      ..color = ink.main
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    for (final (x, y, s) in [(86.0, 34.0, 8.0), (98.0, 22.0, 5.5)]) {
      canvas.drawPath(
        Path()
          ..moveTo(x, y)
          ..lineTo(x + s, y)
          ..lineTo(x, y + s)
          ..lineTo(x + s, y + s),
        z,
      );
    }
  }

  void _receipt(Canvas canvas) {
    final paper = Path()
      ..moveTo(40, 22)
      ..lineTo(80, 22)
      ..lineTo(80, 80);
    for (var i = 0; i < 5; i++) {
      paper
        ..lineTo(76 - i * 8.0, 76)
        ..lineTo(72 - i * 8.0, 80);
    }
    paper.close();
    _shape(canvas, paper, ink.paper);
    final rule = Paint()
      ..color = ink.line.withValues(alpha: 0.35)
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 4; i++) {
      canvas.drawLine(
        Offset(48, 34 + i * 10.0),
        Offset(i.isEven ? 72 : 64, 34 + i * 10.0),
        rule,
      );
    }
    // A gold coin resting on the slip.
    canvas.drawCircle(const Offset(84, 70), 11, _fill(ink.gold));
    canvas.drawCircle(const Offset(84, 70), 11, _stroke);
    canvas.drawCircle(
      const Offset(84, 70),
      6,
      Paint()
        ..color = const Color(0xFFB37A00)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  void _saved(Canvas canvas) {
    final tag = Path()
      ..moveTo(44, 22)
      ..lineTo(76, 22)
      ..lineTo(76, 80)
      ..lineTo(60, 68)
      ..lineTo(44, 80)
      ..close();
    _shape(canvas, tag, ink.main);
    final heart = Path()
      ..moveTo(60, 56)
      ..cubicTo(48, 47, 52, 36, 60, 41)
      ..cubicTo(68, 36, 72, 47, 60, 56)
      ..close();
    canvas.drawPath(heart, _fill(ink.paper));
    _sparkle(canvas, const Offset(88, 32), 5, ink.gold);
    _sparkle(canvas, const Offset(30, 58), 3.5, ink.gold);
  }

  void _photos(Canvas canvas) {
    canvas.save();
    canvas.translate(56, 54);
    canvas.rotate(-0.16);
    _shape(canvas, Path()..addRRect(_r(-28, -22, 28, 22, 5)), ink.paper);
    canvas.restore();
    _shape(canvas, Path()..addRRect(_r(38, 32, 94, 76, 5)), ink.paper);
    final hills = Path()
      ..moveTo(42, 72)
      ..lineTo(58, 52)
      ..lineTo(70, 64)
      ..lineTo(78, 56)
      ..lineTo(90, 72)
      ..close();
    canvas.drawPath(hills, _fill(ink.main));
    canvas.drawCircle(const Offset(82, 44), 5, _fill(ink.gold));
  }

  void _shield(Canvas canvas) {
    final shield = Path()
      ..moveTo(60, 20)
      ..lineTo(84, 28)
      ..quadraticBezierTo(84, 66, 60, 82)
      ..quadraticBezierTo(36, 66, 36, 28)
      ..close();
    _shape(canvas, shield, ink.main);
    canvas.drawPath(
      Path()
        ..moveTo(49, 51)
        ..lineTo(57, 59)
        ..lineTo(72, 42),
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    _sparkle(canvas, const Offset(94, 30), 4.5, ink.gold);
  }

  void _lost(Canvas canvas) {
    // A folded map with a dotted path that ends at a question.
    final map = Path()
      ..moveTo(26, 30)
      ..lineTo(46, 24)
      ..lineTo(74, 30)
      ..lineTo(94, 24)
      ..lineTo(94, 74)
      ..lineTo(74, 80)
      ..lineTo(46, 74)
      ..lineTo(26, 80)
      ..close();
    _shape(canvas, map, ink.paper);
    canvas.drawLine(const Offset(46, 24), const Offset(46, 74), _stroke);
    canvas.drawLine(const Offset(74, 30), const Offset(74, 80), _stroke);
    final dots = Paint()..color = ink.main;
    for (var i = 0; i < 7; i++) {
      final x = 32 + i * 7.0;
      final y = 66 - math.sin(i * 0.9) * 10;
      canvas.drawCircle(Offset(x, y), 1.8, dots);
    }
    final pin = Path()
      ..moveTo(82, 58)
      ..quadraticBezierTo(74, 48, 74, 44)
      ..arcToPoint(const Offset(90, 44), radius: const Radius.circular(8))
      ..quadraticBezierTo(90, 48, 82, 58)
      ..close();
    _shape(canvas, pin, ink.red);
    canvas.drawCircle(const Offset(82, 44), 3, _fill(Colors.white));
  }

  @override
  bool shouldRepaint(_ScenePainter old) => old.scene != scene;
}
