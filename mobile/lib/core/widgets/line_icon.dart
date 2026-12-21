import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../motion/motion.dart';
import 'service_icons.dart';

export 'line_icons.g.dart';

/// One animated line icon: its drawing and the motion it plays when hovered
/// or tapped. The icons are designed in `design/subidha_icons` and exported
/// to `line_icons.g.dart` by `design/subidha_icons/tools/export_flutter.py`.
class LineIcon {
  const LineIcon(this.name, this.frames, this.items, this.tracks);

  final String name;

  /// Length of the motion, in frames at 60 a second.
  final int frames;

  /// Groups and shapes, parents before children, in the order they were drawn
  /// in the design file. The first shape paints on top.
  final List<LineItem> items;

  /// What moves during the motion.
  final List<LineTrack> tracks;
}

/// A group, or a shape with its paths and one paint.
class LineItem {
  const LineItem({
    this.parent = -1,
    this.x = 0,
    this.y = 0,
    this.r = 0,
    this.sx = 1,
    this.sy = 1,
    this.paths,
    this.fill = false,
    this.accent = false,
    this.trim,
    this.active = false,
  });

  final int parent;
  final double x, y, r, sx, sy;

  /// Null for a group.
  final List<LinePath>? paths;

  /// Filled rather than stroked.
  final bool fill;

  /// Painted in the accent colour rather than the icon colour.
  final bool accent;

  /// Start, end and offset of the part of the stroke that is drawn, each a
  /// fraction of its length.
  final List<double>? trim;

  /// The soft fill that grows in when the icon is active.
  final bool active;
}

/// A path inside a shape. [v] holds its numbers:
/// points: 5 per vertex (kind, x, y, a, b), where kind 0 is a corner with
/// radius a, and kind 1 is a smooth point with direction a and reach b;
/// ellipse and rectangle: x, y, width, height (and corner radius);
/// star: width, height, points, inner radius, corner radius.
class LinePath {
  const LinePath.points(this.v, {this.closed = false}) : kind = 0;
  const LinePath.ellipse(this.v) : kind = 1, closed = true;
  const LinePath.rect(this.v) : kind = 2, closed = true;
  const LinePath.star(this.v) : kind = 3, closed = true;

  final int kind;
  final List<double> v;
  final bool closed;
}

/// One property of one item over time. [prop]: 0 x, 1 y, 2 rotation,
/// 3 scale x, 4 scale y, 5 trim start, 6 trim end, 7 trim offset.
/// [keys] holds 7 numbers per key: frame, value, kind (0 hold, 1 straight,
/// 2 eased) and the four numbers of the easing curve.
class LineTrack {
  const LineTrack(this.item, this.prop, this.keys);

  final int item;
  final int prop;
  final List<double> keys;

  double at(double frame) {
    final n = keys.length ~/ 7;
    if (frame <= keys[0]) return keys[1];
    for (var i = 0; i < n - 1; i++) {
      final a = i * 7, b = a + 7;
      if (frame >= keys[b]) continue;
      final from = keys[a + 1], to = keys[b + 1];
      final kind = keys[a + 2];
      if (kind == 0) return from;
      var t = (frame - keys[a]) / (keys[b] - keys[a]);
      if (kind == 2) {
        t = Cubic(
          keys[a + 3],
          keys[a + 4],
          keys[a + 5],
          keys[a + 6],
        ).transform(t.clamp(0.0, 1.0));
      }
      return from + (to - from) * t;
    }
    return keys[(n - 1) * 7 + 1];
  }
}

/// Shows a [LineIcon]. It plays its motion once when the pointer enters or
/// presses it, when a [GlyphHover] around it is hovered or pressed, and when
/// it becomes [active]. While [active] it also shows its soft fill.
///
/// The colour comes from the icon theme around it, like [Icon], and the
/// accent from the colour scheme, unless they are given.
class AppIcon extends StatefulWidget {
  const AppIcon(
    this.icon, {
    this.size,
    this.color,
    this.accent,
    this.active = false,
    this.semanticLabel,
    super.key,
  });

  final LineIcon icon;
  final double? size;
  final Color? color;
  final Color? accent;
  final bool active;
  final String? semanticLabel;

  @override
  State<AppIcon> createState() => _AppIconState();
}

class _AppIconState extends State<AppIcon> with TickerProviderStateMixin {
  late final _play = AnimationController(vsync: this);
  late final _active = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
    value: widget.active ? 1 : 0,
  );

  ValueNotifier<int>? _pulse;

  void _start() {
    if (!mounted || Motion.reduced(context) || _play.isAnimating) return;
    _play.duration = Duration(
      microseconds: (widget.icon.frames * 1e6 / 60).round(),
    );
    _play.forward(from: 0);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final pulse = GlyphHover.pulseOf(context);
    if (pulse == _pulse) return;
    _pulse?.removeListener(_start);
    _pulse = pulse?..addListener(_start);
  }

  @override
  void didUpdateWidget(AppIcon old) {
    super.didUpdateWidget(old);
    if (old.icon != widget.icon) _play.value = 0;
    if (old.active == widget.active) return;
    if (Motion.reduced(context)) {
      _active.value = widget.active ? 1 : 0;
      return;
    }
    if (widget.active) {
      _active.forward();
      _start();
    } else {
      _active.reverse();
    }
  }

  @override
  void dispose() {
    _pulse?.removeListener(_start);
    _play.dispose();
    _active.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = IconTheme.of(context);
    final size = widget.size ?? theme.size ?? 24;
    final color =
        widget.color ?? theme.color ?? Theme.of(context).colorScheme.onSurface;
    final accent = widget.accent ?? Theme.of(context).colorScheme.primary;
    final label = widget.semanticLabel;
    return Semantics(
      label: label,
      image: label != null,
      excludeSemantics: true,
      child: MouseRegion(
        onEnter: (_) => _start(),
        child: Listener(
          onPointerDown: (_) => _start(),
          child: RepaintBoundary(
            child: CustomPaint(
              size: Size.square(size),
              painter: LineIconPainter(
                widget.icon,
                color: color,
                accent: accent,
                play: _play,
                active: _active,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Paints a [LineIcon] at one moment of its motion.
class LineIconPainter extends CustomPainter {
  LineIconPainter(
    this.icon, {
    required this.color,
    required this.accent,
    Animation<double>? play,
    Animation<double>? active,
    this.frame,
    this.activeAmount,
  }) : _play = play,
       _active = active,
       super(repaint: Listenable.merge([play, active]));

  final LineIcon icon;
  final Color color;
  final Color accent;
  final Animation<double>? _play;
  final Animation<double>? _active;

  /// A fixed moment of the motion, in frames, in place of the animation.
  /// Null with no animation draws the icon at rest.
  final double? frame;

  /// A fixed amount of the active fill, 0 to 1, in place of the animation.
  final double? activeAmount;

  static const _stroke = 1.75;
  static const _activeOpacity = 0.32;
  static const _activeFrom = 0.4;

  /// The untransformed outline of every shape, built once per icon.
  static final _outlines = Expando<List<Path?>>();

  /// The solid dots of every stroked shape, built once per icon.
  static final _dots = Expando<List<Path?>>();

  @override
  void paint(Canvas canvas, Size size) {
    final items = icon.items;
    final n = items.length;
    final outlines = _outlines[icon] ??= [
      for (final item in items)
        item.paths == null ? null : _outline(item.paths!),
    ];

    // At rest the icon shows its own values; the motion only applies while
    // it plays, and it ends on those same values.
    final playing = _play?.isAnimating ?? false;
    final at = frame ?? (playing ? _play!.value * icon.frames : null);
    final on =
        activeAmount ?? Curves.easeOutCubic.transform(_active?.value ?? 0);

    // Each item's own values, with the motion laid over them.
    final x = List<double>.generate(n, (i) => items[i].x);
    final y = List<double>.generate(n, (i) => items[i].y);
    final r = List<double>.generate(n, (i) => items[i].r);
    final sx = List<double>.generate(n, (i) => items[i].sx);
    final sy = List<double>.generate(n, (i) => items[i].sy);
    final trims = <int, List<double>>{};
    for (final track in at == null ? const <LineTrack>[] : icon.tracks) {
      final v = track.at(at!);
      final i = track.item;
      switch (track.prop) {
        case 0:
          x[i] = v;
        case 1:
          y[i] = v;
        case 2:
          r[i] = v;
        case 3:
          sx[i] = v;
        case 4:
          sy[i] = v;
        default:
          (trims[i] ??= [...items[i].trim!])[track.prop - 5] = v;
      }
    }

    final world = List<Matrix4?>.filled(n, null);
    for (var i = 0; i < n; i++) {
      final item = items[i];
      var scaleX = sx[i], scaleY = sy[i];
      if (item.active) {
        scaleX = scaleY = _activeFrom + (1 - _activeFrom) * on;
      }
      final m = item.parent < 0
          ? Matrix4.identity()
          : world[item.parent]!.clone();
      m.translateByDouble(x[i], y[i], 0, 1);
      if (r[i] != 0) m.rotateZ(r[i]);
      if (scaleX != 1 || scaleY != 1) m.scaleByDouble(scaleX, scaleY, 1, 1);
      world[i] = m;
    }

    canvas.save();
    canvas.scale(size.width / 24, size.height / 24);
    final paint = Paint()..isAntiAlias = true;
    // The first shape in the file is the one on top, so paint from the end.
    for (var i = n - 1; i >= 0; i--) {
      final item = items[i];
      var outline = outlines[i];
      if (outline == null) continue;
      final shade = item.accent ? accent : color;
      // Drawn inside the shape's own transform, so a shape that is scaled
      // carries its stroke with it, as it does in the design file.
      canvas.save();
      canvas.transform(world[i]!.storage);
      if (item.fill) {
        final opacity = item.active ? _activeOpacity * on : 1.0;
        if (opacity > 0) {
          paint
            ..style = PaintingStyle.fill
            ..color = shade.withValues(alpha: shade.a * opacity);
          canvas.drawPath(outline, paint);
        }
      } else {
        final trim = trims[i] ?? item.trim;
        if (trim != null) outline = _trimmed(outline, trim);
        paint
          ..style = PaintingStyle.stroke
          ..strokeWidth = _stroke
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = shade;
        canvas.drawPath(outline, paint);
        final dots = (_dots[icon] ??= [
          for (final item in items)
            item.paths == null || item.fill ? null : _dotsOf(item.paths!),
        ])[i];
        if (dots != null) {
          paint.style = PaintingStyle.fill;
          canvas.drawPath(dots, paint);
        }
      }
      canvas.restore();
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(LineIconPainter old) =>
      old.icon != icon ||
      old.color != color ||
      old.accent != accent ||
      old.frame != frame ||
      old.activeAmount != activeAmount ||
      old._play != _play ||
      old._active != _active;

  /// A stroked ellipse smaller than the stroke is a solid dot. Stroking so
  /// tight a curve can leave a pinhole, so each is also filled at its outer
  /// size.
  static Path? _dotsOf(List<LinePath> paths) {
    Path? out;
    for (final p in paths) {
      final v = p.v;
      if (p.kind != 1 || v[2] >= _stroke || v[3] >= _stroke) continue;
      _ellipse(
        out ??= Path(),
        v[0],
        v[1],
        (v[2] + _stroke) / 2,
        (v[3] + _stroke) / 2,
      );
    }
    return out;
  }

  /// The part of [path] between two fractions of its length, wrapping round
  /// the start when the offset pushes it past the end.
  static Path _trimmed(Path path, List<double> trim) {
    final out = Path();
    final metrics = path.computeMetrics().toList();
    if (metrics.isEmpty) return out;
    final metric = metrics.first;
    final length = metric.length;
    var offset = trim[2] % 1;
    if (offset < 0) offset += 1;
    var from = length * (trim[0] + offset);
    var to = length * (trim[1] + offset);
    if (to < from) (from, to) = (to, from);
    if (from > length) {
      from -= length;
      to -= length;
    }
    if (to - from <= 0) return out;
    out.addPath(metric.extractPath(from, math.min(to, length)), Offset.zero);
    if (to > length) {
      out.addPath(metric.extractPath(0, to - length), Offset.zero);
    }
    return out;
  }

  static Path _outline(List<LinePath> paths) {
    final out = Path();
    for (final p in paths) {
      final v = p.v;
      switch (p.kind) {
        case 1:
          _ellipse(out, v[0], v[1], v[2] / 2, v[3] / 2);
        case 2:
          final vertices = <double>[
            for (final (dx, dy) in const [
              (-1, -1),
              (1, -1),
              (1, 1),
              (-1, 1),
            ]) ...[0, v[0] + dx * v[2] / 2, v[1] + dy * v[3] / 2, v[4], 0],
          ];
          _points(out, vertices, closed: true);
        case 3:
          final count = v[2].round() * 2;
          final vertices = <double>[
            for (var i = 0; i < count; i++)
              ...() {
                final angle = -math.pi / 2 + i * 2 * math.pi / count;
                final reach = i.isEven ? 1.0 : v[3];
                return [
                  0.0,
                  math.cos(angle) * v[0] / 2 * reach,
                  math.sin(angle) * v[1] / 2 * reach,
                  v[4],
                  0.0,
                ];
              }(),
          ];
          _points(out, vertices, closed: true);
        default:
          _points(out, v, closed: p.closed);
      }
    }
    return out;
  }

  /// A full ellipse that starts at the top and runs clockwise, so a trimmed
  /// stroke starts where it does in the design file.
  static void _ellipse(Path out, double cx, double cy, double rx, double ry) {
    const k = 0.5522847498;
    out
      ..moveTo(cx, cy - ry)
      ..cubicTo(cx + rx * k, cy - ry, cx + rx, cy - ry * k, cx + rx, cy)
      ..cubicTo(cx + rx, cy + ry * k, cx + rx * k, cy + ry, cx, cy + ry)
      ..cubicTo(cx - rx * k, cy + ry, cx - rx, cy + ry * k, cx - rx, cy)
      ..cubicTo(cx - rx, cy - ry * k, cx - rx * k, cy - ry, cx, cy - ry)
      ..close();
  }

  /// Corners and smooth points joined in order. A corner with a radius is
  /// rounded, except the two ends of an open path.
  static void _points(Path out, List<double> v, {required bool closed}) {
    final n = v.length ~/ 5;
    if (n < 2) return;
    bool smooth(int i) => v[i * 5] == 1;
    Offset pos(int i) => Offset(v[i * 5 + 1], v[i * 5 + 2]);
    Offset reach(int i, double sign) {
      final a = v[i * 5 + 3], d = v[i * 5 + 4] * sign;
      return pos(i) + Offset(math.cos(a) * d, math.sin(a) * d);
    }

    // Where a neighbour pulls from: its handle if it is smooth.
    Offset toward(int i, {required bool before}) =>
        smooth(i) ? reach(i, before ? 1 : -1) : pos(i);

    late Offset start;
    var out0 = Offset.zero;
    var previousSmooth = false;

    void corner(int i, {required bool first}) {
      final p = pos(i);
      final radius = v[i * 5 + 3];
      final rounded = radius > 0 && (closed || (i > 0 && i < n - 1));
      if (!rounded) {
        if (first) {
          out.moveTo(p.dx, p.dy);
          start = p;
        } else if (previousSmooth) {
          out.cubicTo(out0.dx, out0.dy, p.dx, p.dy, p.dx, p.dy);
        } else {
          out.lineTo(p.dx, p.dy);
        }
        out0 = p;
        return;
      }
      var toPrev = toward((i - 1 + n) % n, before: true) - p;
      var toNext = toward((i + 1) % n, before: false) - p;
      final prevLength = toPrev.distance, nextLength = toNext.distance;
      toPrev = toPrev / prevLength;
      toNext = toNext / nextLength;
      final rr = math.min(prevLength / 2, math.min(nextLength / 2, radius));
      final angle = math
          .atan2(
            toPrev.dx * toNext.dy - toPrev.dy * toNext.dx,
            toPrev.dx * toNext.dx + toPrev.dy * toNext.dy,
          )
          .abs();
      final ideal = math.min(
        rr,
        (4 / 3) *
            math.tan(math.pi / (2 * ((2 * math.pi) / angle))) *
            rr *
            (angle < math.pi / 2 ? 1 + math.cos(angle) : 2 - math.sin(angle)),
      );
      final into = p + toPrev * rr;
      if (first) {
        out.moveTo(into.dx, into.dy);
        start = into;
      } else if (previousSmooth) {
        out.cubicTo(out0.dx, out0.dy, into.dx, into.dy, into.dx, into.dy);
      } else {
        out.lineTo(into.dx, into.dy);
      }
      final c1 = p + toPrev * (rr - ideal);
      final c2 = p + toNext * (rr - ideal);
      final leave = p + toNext * rr;
      out.cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, leave.dx, leave.dy);
      out0 = leave;
    }

    for (var i = 0; i < n; i++) {
      if (smooth(i)) {
        final p = pos(i), into = reach(i, -1);
        if (i == 0) {
          out.moveTo(p.dx, p.dy);
          start = p;
        } else {
          out.cubicTo(out0.dx, out0.dy, into.dx, into.dy, p.dx, p.dy);
        }
        out0 = reach(i, 1);
        previousSmooth = true;
      } else {
        corner(i, first: i == 0);
        previousSmooth = false;
      }
    }
    if (closed) {
      if (previousSmooth || smooth(0)) {
        final into = smooth(0) ? reach(0, -1) : start;
        out.cubicTo(out0.dx, out0.dy, into.dx, into.dy, start.dx, start.dy);
      }
      out.close();
    }
  }
}

/// Renders [icon] to an image, for previews and tests.
Future<ui.Image> renderLineIcon(
  LineIcon icon, {
  required int size,
  required Color color,
  required Color accent,
  required Color background,
  double? frame,
  double active = 0,
}) {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  final box = Size.square(size.toDouble());
  canvas.drawRect(Offset.zero & box, Paint()..color = background);
  LineIconPainter(
    icon,
    color: color,
    accent: accent,
    frame: frame,
    activeAmount: active,
  ).paint(canvas, box);
  return recorder.endRecording().toImage(size, size);
}
