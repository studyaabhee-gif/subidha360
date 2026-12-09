import 'package:flutter/material.dart';

import '../../../core/l10n/tr.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/motion/motion.dart';
import '../../../core/theme/app_theme.dart';
import '../domain/job.dart';

/// Where a job is on its normal path. Off-path endings such as cancellation
/// have no step, so the page explains those in its banner instead.
/// An open job moves from "Posted" to "Bids" once the first bid arrives.
int? progressStep(Job job) => switch (job.status) {
  JobStatus.broadcasting ||
  JobStatus.escalating ||
  JobStatus.manualFallback => job.bidCount > 0 ? 1 : 0,
  JobStatus.accepted => 2,
  JobStatus.inProgress => 3,
  JobStatus.completed => 4,
  _ => null,
};

class JobProgress extends StatelessWidget {
  const JobProgress({required this.step, super.key});

  static const _labels = ['Posted', 'Bids', 'Hired', 'Working', 'Done'];

  final int step;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Semantics(
      label: tr('Job progress: {0}', [tr(_labels[step])]),
      child: ExcludeSemantics(
        child: Row(
          children: [
            for (var i = 0; i < _labels.length; i++)
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      height: 5,
                      margin: const EdgeInsets.only(right: AppTheme.gapXs),
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(
                        color: context.palette.line,
                        borderRadius: BorderRadius.circular(99),
                      ),
                      // Reached steps fill in one after another, left to right.
                      child: Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: _Fill(
                          reached: i <= step,
                          delay: i,
                          color: colors.primary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        // The step the job is on now pulses gently, until done.
                        if (i == step && step < _labels.length - 1) ...[
                          PulseRing(
                            color: colors.primary,
                            size: 7,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: colors.primary,
                                shape: BoxShape.circle,
                              ),
                              child: const SizedBox.square(dimension: 7),
                            ),
                          ),
                          const SizedBox(width: AppTheme.gapXs),
                        ],
                        Flexible(
                          child: Text(
                            tr(_labels[i]),
                            overflow: TextOverflow.ellipsis,
                            style: context.text.labelSmall!.copyWith(
                              color: i <= step
                                  ? colors.onSurface
                                  : context.palette.muted,
                              fontWeight: i == step ? FontWeight.w700 : null,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// One step's bar filling up. Steps reached later fill a moment after the
/// ones before, so the bar sweeps along to where the job is now.
class _Fill extends StatelessWidget {
  const _Fill({
    required this.reached,
    required this.delay,
    required this.color,
  });

  final bool reached;
  final int delay;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final bar = ColoredBox(color: color, child: const SizedBox.expand());
    if (Motion.reduced(context)) {
      return FractionallySizedBox(widthFactor: reached ? 1 : 0, child: bar);
    }
    const each = 260;
    final start = delay / 5;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: reached ? 1 : 0),
      duration: const Duration(milliseconds: each * 5),
      curve: Interval(start, (start + 0.3).clamp(0, 1), curve: Curves.easeOut),
      child: bar,
      builder: (_, t, child) =>
          FractionallySizedBox(widthFactor: t, child: child),
    );
  }
}
