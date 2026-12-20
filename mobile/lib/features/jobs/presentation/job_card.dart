import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/tr.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/extensions/date_extensions.dart';
import '../../../core/extensions/money_extensions.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/schedule_picker.dart';
import '../../../core/widgets/service_icons.dart';
import '../../../core/widgets/ui.dart';
import '../../chat/providers/chat_providers.dart';
import '../domain/calendar.dart';
import '../domain/categories.dart';
import '../domain/job.dart';
import '../domain/job_guidance.dart';
import '../providers/job_providers.dart';

class JobCard extends ConsumerWidget {
  const JobCard({required this.job, this.showAddress = false, super.key});

  final Job job;

  /// Providers need to judge the distance before bidding.
  final bool showAddress;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final category = categoryOf(job.categoryId);
    final unread = ref.watch(chatUnreadProvider).value?.forJob(job.id) ?? 0;
    // In the provider's feed, mark jobs at a time they are already booked.
    final booked =
        showAddress &&
        job.status.isOpen &&
        bookedAt(ref.watch(assignedJobsProvider).value ?? const [], job) !=
            null;
    final muted = context.text.bodySmall!.copyWith(
      color: context.palette.muted,
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: AppTheme.gapMd),
      child: AppCard(
        onTap: () => context.push('/jobs/${job.id}'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Flies into place on the job page when the card is opened.
                Hero(
                  tag: jobHeroTag(job.id),
                  child: ServiceGlyph(categoryId: category.id, size: 44),
                ),
                const SizedBox(width: AppTheme.gapMd),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        job.description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: context.text.titleSmall!.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${category.name} · ${job.createdAt.timeAgo()}',
                        style: muted,
                      ),
                      if (showAddress) ...[
                        const SizedBox(height: 2),
                        Text(
                          '${job.address} · '
                          '${scheduleLabel(job.preferredDate, job.preferredSlot)}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: muted,
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppTheme.gapMd),
            Row(
              children: [
                Expanded(
                  child: Wrap(
                    spacing: AppTheme.gapXs,
                    runSpacing: AppTheme.gapXs,
                    children: [
                      Pill(label: job.statusLabel, tone: job.status.tone),
                      if (booked)
                        Pill(
                          label: tr('You are booked then'),
                          tone: Tone.warning,
                          icon: Icons.event_busy_outlined,
                        ),
                      if (job.isFixedPrice && job.status.isOpen)
                        Pill(
                          label: tr('Book now'),
                          tone: Tone.brand,
                          icon: Icons.bolt_rounded,
                        ),
                      if (job.repeatId != null)
                        Pill(
                          label: tr('Regular booking'),
                          tone: Tone.neutral,
                          icon: Icons.event_repeat_rounded,
                        ),
                      if (unread > 0)
                        Pill(
                          label: unread == 1
                              ? tr('1 new message')
                              : tr('{0} new messages', [unread]),
                          tone: Tone.info,
                          icon: Icons.forum_outlined,
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: AppTheme.gapSm),
                Text(_trailing, style: context.text.labelMedium),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String get _trailing {
    if (job.escrowAmountPaisa > 0) return job.escrowAmountPaisa.asRupees;
    if (!job.status.isOpen) return '';
    return switch (job.bidCount) {
      0 => tr('No bids yet'),
      1 => tr('1 bid'),
      final count => tr('{0} bids', [count]),
    };
  }
}

/// Links a job's icon on a card to the same icon on its page, so opening the
/// card carries the icon across.
String jobHeroTag(String jobId) => 'job-icon-$jobId';
