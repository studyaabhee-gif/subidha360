import 'package:flutter/material.dart';

import '../extensions/context_extensions.dart';
import '../motion/motion.dart';
import 'ui.dart';

/// Pull to refresh, with the Subidha360 mark dropping in and spinning while
/// the page reloads, in place of the plain spinner.
class BrandRefresh extends StatefulWidget {
  const BrandRefresh({required this.onRefresh, required this.child, super.key});

  final Future<void> Function() onRefresh;
  final Widget child;

  @override
  State<BrandRefresh> createState() => _BrandRefreshState();
}

class _BrandRefreshState extends State<BrandRefresh>
    with SingleTickerProviderStateMixin {
  RefreshIndicatorStatus? _status;
  late final _spin = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void dispose() {
    _spin.dispose();
    super.dispose();
  }

  void _changed(RefreshIndicatorStatus? status) {
    if (!mounted) return;
    setState(() => _status = status);
    if (status == RefreshIndicatorStatus.refresh && Motion.looping(context)) {
      _spin.repeat();
    } else if (status == null || status == RefreshIndicatorStatus.done) {
      _spin.stop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final showing =
        _status != null &&
        _status != RefreshIndicatorStatus.done &&
        _status != RefreshIndicatorStatus.canceled;
    final armed =
        _status == RefreshIndicatorStatus.armed ||
        _status == RefreshIndicatorStatus.refresh;
    // The mark waits just above the page, slid up by a paint transform that
    // the Stack does not clip. Clip it here, or on wide screens it shows over
    // the top bar drawn above the page.
    return ClipRect(
      child: Stack(
        children: [
          RefreshIndicator.noSpinner(
            onRefresh: widget.onRefresh,
            onStatusChange: _changed,
            child: widget.child,
          ),
          Positioned(
            top: 12,
            left: 0,
            right: 0,
            child: IgnorePointer(
              child: Center(
                child: AnimatedSlide(
                  offset: showing ? Offset.zero : const Offset(0, -1.6),
                  duration: Motion.fast,
                  curve: Motion.curve,
                  child: AnimatedScale(
                    scale: armed ? 1 : 0.8,
                    duration: Motion.fast,
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: context.colors.surface,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.18),
                            blurRadius: 10,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: RotationTransition(
                        turns: _spin,
                        child: const BrandMark(size: 30),
                      ),
                    ),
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
