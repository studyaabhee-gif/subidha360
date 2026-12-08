import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/support/data/support_api.dart';
import '../l10n/tr.dart';
import '../motion/motion.dart';

/// The festivals the team can dress the site for, with a greeting and a
/// drawing for each.
enum Festival {
  dashain('dashain'),
  tihar('tihar'),
  holi('holi'),
  losar('losar'),
  newYear('new_year');

  const Festival(this.key);

  final String key;

  static Festival? of(String key) =>
      values.where((f) => f.key == key).firstOrNull;

  String get greeting => switch (this) {
    Festival.dashain => tr('Happy Dashain from all of us at Subidha360'),
    Festival.tihar => tr('Happy Tihar! May your home be full of light'),
    Festival.holi => tr('Happy Holi! Have a colourful day'),
    Festival.losar => tr('Happy Losar! Wishing you a good new year'),
    Festival.newYear => tr('Happy New Year from Subidha360'),
  };

  /// English names for the admin picker.
  String get name => switch (this) {
    Festival.dashain => 'Dashain',
    Festival.tihar => 'Tihar',
    Festival.holi => 'Holi',
    Festival.losar => 'Losar',
    Festival.newYear => 'Nepali New Year',
  };

  (Color, Color) get colors => switch (this) {
    Festival.dashain => (const Color(0xFF9E1B32), const Color(0xFFD9483B)),
    Festival.tihar => (const Color(0xFF2B1240), const Color(0xFF5A2A6E)),
    Festival.holi => (const Color(0xFF7B2FBF), const Color(0xFFE0457B)),
    Festival.losar => (const Color(0xFF0F4C81), const Color(0xFF2A7DB8)),
    Festival.newYear => (const Color(0xFF0B2545), const Color(0xFF1565D8)),
  };
}

/// A slim festive band under the site header, shown only while the team has
/// chosen a festival in the admin settings.
class FestivalStrip extends ConsumerWidget {
  const FestivalStrip({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final festival = Festival.of(ref.watch(festivalProvider).value ?? '');
    if (festival == null) return const SizedBox.shrink();
    final (from, to) = festival.colors;
    return Semantics(
      label: festival.greeting,
      excludeSemantics: true,
      child: Container(
        height: 46,
        decoration: BoxDecoration(gradient: LinearGradient(colors: [from, to])),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Positioned.fill(child: _FestivalArt(festival)),
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 56),
                child: Text(
                  festival.greeting,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    shadows: [Shadow(blurRadius: 6, color: Colors.black38)],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FestivalArt extends StatefulWidget {
  const _FestivalArt(this.festival);

  final Festival festival;

  @override
  State<_FestivalArt> createState() => _FestivalArtState();
}

class _FestivalArtState extends State<_FestivalArt>
    with SingleTickerProviderStateMixin, LoopingTicker {
  @override
  Duration get period => const Duration(seconds: 6);

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: CustomPaint(painter: _FestivalPainter(widget.festival, loop)),
    );
  }
}

/// Original drawings: kites for Dashain, oil lamps for Tihar, colour powder
/// for Holi, prayer flags for Losar and fireworks for the new year.
class _FestivalPainter extends CustomPainter {
  _FestivalPainter(this.festival, this.time) : super(repaint: time);

  final Festival festival;
  final Animation<double> time;

  @override
  void paint(Canvas canvas, Size size) {
    final t = time.value;
    switch (festival) {
      case Festival.dashain:
        _kites(canvas, size, t);
      case Festival.tihar:
        _lamps(canvas, size, t);
      case Festival.holi:
        _powder(canvas, size, t);
      case Festival.losar:
        _flags(canvas, size, t);
      case Festival.newYear:
        _fireworks(canvas, size, t);
    }
  }

  void _kites(Canvas canvas, Size size, double t) {
    const colors = [Color(0xFFF2B25F), Color(0xFF3DDC84), Color(0xFF7FD3FF)];
    for (var i = 0; i < 3; i++) {
      final side = i.isEven ? 0.06 : 0.92;
      final x =
          size.width * (side + 0.03 * i) +
          math.sin((t + i / 3) * 2 * math.pi) * 6;
      final y = size.height * 0.45 + math.cos((t + i / 3) * 2 * math.pi) * 5;
      final s = 9.0 - i;
      final kite = Path()
        ..moveTo(x, y - s)
        ..lineTo(x + s * 0.8, y)
        ..lineTo(x, y + s)
        ..lineTo(x - s * 0.8, y)
        ..close();
      canvas.drawPath(kite, Paint()..color = colors[i]);
      final tail = Path()..moveTo(x, y + s);
      for (var k = 1; k <= 4; k++) {
        tail.lineTo(x + math.sin(t * 6 + k) * 3, y + s + k * 4);
      }
      canvas.drawPath(
        tail,
        Paint()
          ..color = Colors.white70
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1,
      );
    }
  }

  void _lamps(Canvas canvas, Size size, double t) {
    final count = (size.width / 70).floor().clamp(4, 24);
    for (var i = 0; i < count; i++) {
      final x = size.width * (i + 0.5) / count;
      // Only the outer lamps, so the greeting stays clear.
      if ((x - size.width / 2).abs() < size.width * 0.28) continue;
      final y = size.height * 0.72;
      canvas.drawPath(
        Path()
          ..moveTo(x - 8, y)
          ..quadraticBezierTo(x, y + 9, x + 8, y)
          ..close(),
        Paint()..color = const Color(0xFFB5652B),
      );
      final flicker = 0.8 + 0.2 * math.sin((t * 6 + i * 1.7) * math.pi);
      canvas.drawCircle(
        Offset(x, y - 6),
        9 * flicker,
        Paint()
          ..color = const Color(0xFFFFC857).withValues(alpha: 0.25)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
      );
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(x, y - 5),
          width: 5,
          height: 10 * flicker,
        ),
        Paint()..color = const Color(0xFFFFD36B),
      );
    }
  }

  void _powder(Canvas canvas, Size size, double t) {
    const colors = [
      Color(0xFFFFD23F),
      Color(0xFF3BCEAC),
      Color(0xFFEE4266),
      Color(0xFF540D6E),
      Color(0xFF0EAD69),
    ];
    final rnd = math.Random(7);
    for (var i = 0; i < 26; i++) {
      final edge = rnd.nextBool()
          ? rnd.nextDouble() * 0.2
          : 0.8 + rnd.nextDouble() * 0.2;
      final x = size.width * edge;
      final phase = (t + rnd.nextDouble()) % 1;
      final y = size.height * (1 - phase);
      canvas.drawCircle(
        Offset(x, y),
        2 + rnd.nextDouble() * 4,
        Paint()..color = colors[i % colors.length].withValues(alpha: 1 - phase),
      );
    }
  }

  void _flags(Canvas canvas, Size size, double t) {
    // Blue, white, red, green, yellow, repeated along a gently waving line.
    const colors = [
      Color(0xFF2F6FDE),
      Colors.white,
      Color(0xFFD7263D),
      Color(0xFF1B998B),
      Color(0xFFF4C430),
    ];
    final line = Paint()
      ..color = Colors.white54
      ..strokeWidth = 1;
    canvas.drawLine(Offset(0, 6), Offset(size.width, 6), line);
    const w = 14.0;
    for (var i = 0; i * (w + 6) < size.width; i++) {
      final x = i * (w + 6) + 3;
      final sway = math.sin((t * 2 + i * 0.35) * math.pi) * 2;
      canvas.drawRect(
        Rect.fromLTWH(x + sway, 6, w, 14),
        Paint()..color = colors[i % colors.length].withValues(alpha: 0.9),
      );
    }
  }

  void _fireworks(Canvas canvas, Size size, double t) {
    const colors = [Color(0xFFF2B25F), Color(0xFF7FD3FF), Color(0xFFFF7EB6)];
    for (var b = 0; b < 3; b++) {
      final p = (t + b / 3) % 1;
      final center = Offset(
        size.width * [0.08, 0.9, 0.2][b],
        size.height * [0.4, 0.5, 0.6][b],
      );
      final r = 4 + p * 16;
      for (var k = 0; k < 10; k++) {
        final a = k / 10 * 2 * math.pi;
        canvas.drawCircle(
          center + Offset(math.cos(a), math.sin(a)) * r,
          1.6,
          Paint()..color = colors[b].withValues(alpha: 1 - p),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_FestivalPainter old) =>
      old.festival != festival || old.time != time;
}
