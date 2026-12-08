import 'package:flutter/material.dart';

import 'motion.dart';

/// A very slow zoom across a photo, so a still hero image feels alive.
class KenBurns extends StatefulWidget {
  const KenBurns({required this.child, this.zoom = 0.08, super.key});

  final Widget child;
  final double zoom;

  @override
  State<KenBurns> createState() => _KenBurnsState();
}

class _KenBurnsState extends State<KenBurns>
    with SingleTickerProviderStateMixin, LoopingTicker {
  @override
  Duration get period => const Duration(seconds: 18);

  @override
  bool get reverse => true;

  @override
  Widget build(BuildContext context) {
    return ClipRect(
      child: AnimatedBuilder(
        animation: loop,
        child: widget.child,
        builder: (_, child) {
          final t = Curves.easeInOut.transform(loop.value);
          return Transform.scale(
            scale: 1 + widget.zoom * t,
            alignment: Alignment(-0.3 + 0.6 * t, -0.2),
            child: child,
          );
        },
      ),
    );
  }
}

/// Moves its child slower than the page scrolls, for depth. The child is drawn
/// taller than the space and slides within it.
class Parallax extends StatelessWidget {
  const Parallax({required this.child, this.depth = 0.3, super.key});

  final Widget child;

  /// How much taller than the space the child is drawn.
  final double depth;

  @override
  Widget build(BuildContext context) {
    final scrollable = Scrollable.maybeOf(context);
    if (scrollable == null || Motion.reduced(context)) return child;
    return ClipRect(
      child: Flow(
        delegate: _ParallaxDelegate(
          scrollable: scrollable,
          item: context,
          depth: depth,
        ),
        children: [child],
      ),
    );
  }
}

class _ParallaxDelegate extends FlowDelegate {
  _ParallaxDelegate({
    required this.scrollable,
    required this.item,
    required this.depth,
  }) : super(repaint: scrollable.position);

  final ScrollableState scrollable;
  final BuildContext item;
  final double depth;

  @override
  BoxConstraints getConstraintsForChild(int i, BoxConstraints constraints) =>
      BoxConstraints.tightFor(
        width: constraints.maxWidth,
        height: constraints.maxHeight * (1 + depth),
      );

  @override
  void paintChildren(FlowPaintingContext context) {
    final viewport = scrollable.context.findRenderObject();
    final box = item.findRenderObject();
    var fraction = 0.5;
    if (viewport is RenderBox &&
        box is RenderBox &&
        box.hasSize &&
        box.attached &&
        viewport.attached) {
      final top = box.localToGlobal(Offset.zero, ancestor: viewport).dy;
      final extent = scrollable.position.viewportDimension;
      fraction = ((top + box.size.height / 2) / extent).clamp(0.0, 1.0);
    }
    final extra = context.size.height * depth;
    context.paintChild(
      0,
      transform: Matrix4.translationValues(0, -extra * fraction, 0),
    );
  }

  @override
  bool shouldRepaint(_ParallaxDelegate old) =>
      old.scrollable != scrollable || old.depth != depth;
}

/// A number that counts up when first shown, and rolls to new values, like a
/// counter turning.
class CountUp extends StatelessWidget {
  const CountUp({
    required this.value,
    required this.format,
    this.style,
    this.from = 0,
    this.duration = const Duration(milliseconds: 1100),
    super.key,
  });

  final num value;
  final String Function(num value) format;
  final TextStyle? style;
  final num from;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    if (Motion.reduced(context)) return Text(format(value), style: style);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: from.toDouble(), end: value.toDouble()),
      duration: duration,
      curve: Curves.easeOutCubic,
      builder: (_, v, _) =>
          Text(format(value is int ? v.round() : v), style: style),
    );
  }
}

/// Types phrases out one letter at a time, pauses, deletes them and moves on:
/// a hint that shows what people can search for.
class TypewriterText extends StatefulWidget {
  const TypewriterText({
    required this.phrases,
    required this.builder,
    this.prefix = '',
    super.key,
  });

  final List<String> phrases;
  final String prefix;
  final Widget Function(BuildContext context, String text) builder;

  @override
  State<TypewriterText> createState() => _TypewriterTextState();
}

class _TypewriterTextState extends State<TypewriterText>
    with SingleTickerProviderStateMixin, LoopingTicker {
  // Each phrase: type (60%), hold (25%), delete (15%).
  static const _perPhrase = 3200;

  @override
  Duration get period =>
      Duration(milliseconds: _perPhrase * widget.phrases.length);

  String _text() {
    if (!loop.isAnimating || widget.phrases.isEmpty) {
      return widget.prefix + (widget.phrases.firstOrNull ?? '');
    }
    final count = widget.phrases.length;
    final position = loop.value * count;
    final phrase = widget.phrases[position.floor() % count];
    final p = position - position.floor();
    double shown;
    if (p < 0.6) {
      shown = p / 0.6;
    } else if (p < 0.85) {
      shown = 1;
    } else {
      shown = 1 - (p - 0.85) / 0.15;
    }
    final letters = (phrase.length * shown).round().clamp(0, phrase.length);
    return '${widget.prefix}${phrase.substring(0, letters)}';
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: loop,
      builder: (context, _) => widget.builder(context, _text()),
    );
  }
}
