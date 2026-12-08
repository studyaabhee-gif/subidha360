import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/tr.dart';

/// Two photos of the same spot, one over the other, with a handle to drag
/// across: the "before" on the left, the "after" on the right.
class BeforeAfter extends StatefulWidget {
  const BeforeAfter({required this.before, required this.after, super.key});

  final Widget before;
  final Widget after;

  @override
  State<BeforeAfter> createState() => _BeforeAfterState();
}

class _BeforeAfterState extends State<BeforeAfter> {
  var _split = 0.5;

  void _move(double dx, double width) {
    if (width <= 0) return;
    setState(() => _split = (_split + dx / width).clamp(0.0, 1.0));
  }

  void _nudge(double by) => setState(() => _split = (_split + by).clamp(0, 1));

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final width = box.maxWidth;
        final x = width * _split;
        return Semantics(
          label: tr('Before and after photos'),
          value: tr('{0}% after', [((1 - _split) * 100).round()]),
          increasedValue: tr('{0}% after', [
            ((1 - (_split - 0.1).clamp(0, 1)) * 100).round(),
          ]),
          decreasedValue: tr('{0}% after', [
            ((1 - (_split + 0.1).clamp(0, 1)) * 100).round(),
          ]),
          onIncrease: () => _nudge(-0.1),
          onDecrease: () => _nudge(0.1),
          child: Focus(
            onKeyEvent: (_, event) {
              if (event is KeyUpEvent) return KeyEventResult.ignored;
              if (event.logicalKey == LogicalKeyboardKey.arrowLeft) {
                _nudge(-0.05);
                return KeyEventResult.handled;
              }
              if (event.logicalKey == LogicalKeyboardKey.arrowRight) {
                _nudge(0.05);
                return KeyEventResult.handled;
              }
              return KeyEventResult.ignored;
            },
            child: MouseRegion(
              cursor: SystemMouseCursors.resizeColumn,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onHorizontalDragUpdate: (d) => _move(d.delta.dx, width),
                onTapDown: (d) => setState(
                  () => _split = (d.localPosition.dx / width).clamp(0.0, 1.0),
                ),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    widget.after,
                    ClipRect(clipper: _LeftOf(x), child: widget.before),
                    Positioned(
                      left: x - 1,
                      top: 0,
                      bottom: 0,
                      child: const ColoredBox(
                        color: Colors.white,
                        child: SizedBox(width: 2),
                      ),
                    ),
                    Positioned(
                      left: x - 16,
                      top: 0,
                      bottom: 0,
                      child: Center(
                        child: Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.25),
                                blurRadius: 8,
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.compare_arrows_rounded,
                            size: 18,
                            color: Color(0xFF162238),
                          ),
                        ),
                      ),
                    ),
                    _Tag(
                      tr('Before'),
                      Alignment.topLeft,
                      visible: _split > 0.2,
                    ),
                    _Tag(
                      tr('After'),
                      Alignment.topRight,
                      visible: _split < 0.8,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _LeftOf extends CustomClipper<Rect> {
  _LeftOf(this.x);

  final double x;

  @override
  Rect getClip(Size size) => Rect.fromLTWH(0, 0, x, size.height);

  @override
  bool shouldReclip(_LeftOf old) => old.x != x;
}

class _Tag extends StatelessWidget {
  const _Tag(this.text, this.alignment, {required this.visible});

  final String text;
  final Alignment alignment;
  final bool visible;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: alignment,
      child: AnimatedOpacity(
        opacity: visible ? 1 : 0,
        duration: const Duration(milliseconds: 150),
        child: Container(
          margin: const EdgeInsets.all(6),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.55),
            borderRadius: BorderRadius.circular(99),
          ),
          child: Text(
            text,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}
