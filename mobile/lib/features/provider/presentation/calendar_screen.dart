import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../core/l10n/tr.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/brand_refresh.dart';
import '../../../core/widgets/schedule_picker.dart';
import '../../../core/widgets/service_icons.dart';
import '../../../core/widgets/ui.dart';
import '../../jobs/domain/calendar.dart';
import '../../jobs/domain/categories.dart';
import '../../jobs/domain/job.dart';
import '../../jobs/domain/job_guidance.dart';
import '../../jobs/providers/job_providers.dart';
import '../data/provider_api.dart';
import '../domain/provider_models.dart';

/// The days a provider does not work, from their hours: days marked off, and
/// weekdays with no time windows.
bool isDayOff(Availability? hours, DateTime day) {
  if (hours == null) return false;
  if (hours.daysOff.contains(isoDate(day))) return true;
  final windows = hours.weekly[weekdays[day.weekday % 7]];
  return windows != null && windows.isEmpty;
}

/// A provider's booked jobs over the next two weeks, day by day.
class CalendarScreen extends ConsumerWidget {
  const CalendarScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final booked = ref.watch(calendarProvider);
    final hours = ref.watch(myProviderStateProvider).value?.availability;
    return Scaffold(
      appBar: AppBar(title: Text(tr('Calendar'))),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: switch (booked) {
            AsyncData(:final value) => BrandRefresh(
              onRefresh: () async {
                ref.invalidate(calendarProvider);
                await ref.read(calendarProvider.future);
              },
              child: _Agenda(jobs: value, hours: hours),
            ),
            AsyncError() => EmptyState(
              icon: Icons.cloud_off_rounded,
              title: tr("Couldn't load your calendar"),
              message: tr('Check your connection and try again.'),
              action: OutlinedButton(
                onPressed: () => ref.invalidate(calendarProvider),
                child: Text(tr('Try again')),
              ),
            ),
            _ => const Padding(
              padding: EdgeInsets.all(AppTheme.gapLg),
              child: SkeletonCards(count: 3),
            ),
          },
        ),
      ),
    );
  }
}

class _Agenda extends StatelessWidget {
  const _Agenda({required this.jobs, required this.hours});

  final List<Job> jobs;
  final Availability? hours;

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    final soon = [
      for (final j in jobs)
        if ((j.preferredDate ?? '').isEmpty) j,
    ];
    final days = calendarDays(jobs, today: today, iso: isoDate);
    return ListView(
      padding: const EdgeInsets.all(AppTheme.gapLg),
      children: [
        Text(
          tr(
            'Jobs you are booked for. You cannot be booked twice for the same '
            'time, so bids for a taken time are blocked.',
          ),
          style: context.text.bodyMedium!.copyWith(
            color: context.palette.muted,
          ),
        ),
        const SizedBox(height: AppTheme.gapLg),
        if (soon.isNotEmpty) ...[
          _DayHeader(
            title: tr('As soon as possible'),
            note: soon.length == 1
                ? tr('1 job')
                : tr('{0} jobs', [soon.length]),
          ),
          for (final j in soon) CalendarJobRow(job: j),
          const SizedBox(height: AppTheme.gapMd),
        ],
        for (final day in days) ...[
          _DayHeader(
            title: friendlyDate(day.date, today),
            note: switch (day.jobs.length) {
              0 when isDayOff(hours, DateTime.parse(day.date)) => tr('Day off'),
              0 => tr('Free'),
              1 => tr('1 job'),
              final n => tr('{0} jobs', [n]),
            },
            busy: day.jobs.isNotEmpty,
          ),
          for (final j in day.jobs) CalendarJobRow(job: j),
          SizedBox(height: day.jobs.isEmpty ? AppTheme.gapXs : AppTheme.gapMd),
        ],
      ],
    );
  }
}

class _DayHeader extends StatelessWidget {
  const _DayHeader({required this.title, required this.note, this.busy = true});

  final String title;
  final String note;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final muted = context.palette.muted;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppTheme.gapSm),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: context.text.titleSmall!.copyWith(
                color: busy ? null : muted,
              ),
            ),
          ),
          Text(note, style: context.text.labelMedium!.copyWith(color: muted)),
        ],
      ),
    );
  }
}

/// One booked job: its time window, service and place.
class CalendarJobRow extends StatelessWidget {
  const CalendarJobRow({required this.job, super.key});

  final Job job;

  @override
  Widget build(BuildContext context) {
    final category = categoryOf(job.categoryId);
    final muted = context.text.bodySmall!.copyWith(
      color: context.palette.muted,
    );
    final slot = timeSlots[job.preferredSlot];
    return Padding(
      padding: const EdgeInsets.only(bottom: AppTheme.gapSm),
      child: AppCard(
        onTap: () => context.push('/jobs/${job.id}'),
        child: Row(
          children: [
            ServiceGlyph(categoryId: category.id, size: 40),
            const SizedBox(width: AppTheme.gapMd),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    slot == null ? category.name : tr(slot),
                    style: context.text.titleSmall,
                  ),
                  Text(
                    slot == null
                        ? job.address
                        : '${category.name} · ${job.address}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: muted,
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppTheme.gapSm),
            Pill(
              label: job.status == JobStatus.inProgress
                  ? tr('In progress')
                  : tr('Booked'),
              tone: job.status.tone,
            ),
          ],
        ),
      ),
    );
  }
}
