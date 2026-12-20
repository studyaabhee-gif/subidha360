import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../core/l10n/tr.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/brand_refresh.dart';
import '../../../core/widgets/glass_sheet.dart';
import '../../../core/widgets/schedule_picker.dart';
import '../../../core/widgets/ui.dart';
import '../../catalog/data/catalog_repository.dart';
import '../../catalog/domain/catalog.dart';
import '../data/job_repository.dart';
import '../domain/categories.dart';
import '../domain/job.dart';
import '../domain/repeat_plan.dart';
import '../providers/job_providers.dart';

/// What a plan books, such as "Deep cleaning" or "Plumbing".
String repeatTitle(WidgetRef ref, RepeatPlan plan) {
  final catalog = ref.watch(catalogProvider).value;
  final service = plan.serviceId.isEmpty
      ? null
      : catalog?.serviceById(plan.serviceId)?.displayName;
  return service ?? categoryOf(plan.categoryId).name;
}

/// "Every week, 10 AM to 12 PM".
String repeatRhythm(RepeatPlan plan) =>
    '${plan.every.label}, ${tr(timeSlots[plan.slot] ?? plan.slot)}';

/// Sets up a regular booking from a finished job.
Future<void> showRepeatSheet(BuildContext context, Job job) async {
  final plan = await showGlassSheet<RepeatPlan>(
    context: context,
    isScrollControlled: true,
    constraints: const BoxConstraints(maxWidth: 560),
    builder: (_) => RepeatSheet(job: job),
  );
  if (plan != null && context.mounted) {
    context.showMessage(
      tr('Done. We will post each visit two days before, starting {0}.', [
        friendlyDate(isoDate(plan.nextDate)),
      ]),
    );
  }
}

class RepeatSheet extends ConsumerStatefulWidget {
  const RepeatSheet({required this.job, super.key});

  final Job job;

  @override
  ConsumerState<RepeatSheet> createState() => _RepeatSheetState();
}

class _RepeatSheetState extends ConsumerState<RepeatSheet> {
  var _every = RepeatEvery.weekly;
  late String? _date = isoDate(DateTime.now().add(const Duration(days: 7)));
  late String? _slot = widget.job.preferredSlot ?? timeSlots.keys.elementAt(1);
  var _busy = false;

  Future<void> _save() async {
    final date = _date;
    final slot = _slot;
    if (date == null || slot == null) return;
    setState(() => _busy = true);
    try {
      final plan = await ref
          .read(jobRepositoryProvider)
          .createRepeat(
            widget.job.id,
            every: _every,
            firstDate: date,
            slot: slot,
          );
      ref
        ..invalidate(repeatsProvider)
        ..invalidate(jobRepeatProvider(widget.job.id));
      if (mounted) Navigator.of(context).pop(plan);
    } catch (error) {
      if (mounted) context.showError(error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final muted = context.text.bodyMedium!.copyWith(
      color: context.palette.muted,
    );
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppTheme.gapXl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(tr('Book this regularly'), style: context.text.titleLarge),
            const SizedBox(height: AppTheme.gapXs),
            Text(
              tr(
                'We post each visit two days ahead and ask the same provider '
                'first. You still accept the price each time, so nothing is '
                'paid without you.',
              ),
              style: muted,
            ),
            const SizedBox(height: AppTheme.gapLg),
            Text(tr('How often'), style: context.text.titleSmall),
            const SizedBox(height: AppTheme.gapSm),
            Wrap(
              spacing: AppTheme.gapSm,
              runSpacing: AppTheme.gapSm,
              children: [
                for (final every in RepeatEvery.values)
                  ChoiceChip(
                    label: Text(every.label),
                    selected: _every == every,
                    showCheckmark: false,
                    selectedColor: context.colors.primaryContainer,
                    backgroundColor: context.colors.surface,
                    side: BorderSide(color: context.palette.line),
                    onSelected: (_) => setState(() => _every = every),
                  ),
              ],
            ),
            const SizedBox(height: AppTheme.gapLg),
            Text(tr('First visit'), style: context.text.titleSmall),
            const SizedBox(height: AppTheme.gapSm),
            SchedulePicker(
              date: _date,
              slot: _slot,
              allowSoon: false,
              fromDay: 1,
              dayCount: 14,
              onChanged: (date, slot) => setState(() {
                _date = date;
                _slot = slot;
              }),
            ),
            const SizedBox(height: AppTheme.gapXl),
            FilledButton.icon(
              onPressed: _busy ? null : _save,
              icon: const Icon(Icons.event_repeat_rounded),
              label: BusyLabel(tr('Start regular booking'), busy: _busy),
            ),
          ],
        ),
      ),
    );
  }
}

/// The regular bookings a customer has set up.
class RepeatsScreen extends ConsumerWidget {
  const RepeatsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plans = ref.watch(repeatsProvider);
    return Scaffold(
      appBar: AppBar(title: Text(tr('Regular bookings'))),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: switch (plans) {
            AsyncData(:final value) when value.isEmpty => EmptyState(
              icon: Icons.event_repeat_rounded,
              title: tr('No regular bookings yet'),
              message: tr(
                'Open a finished job and choose Book this regularly, for '
                'weekly cleaning or a monthly service.',
              ),
            ),
            AsyncData(:final value) => BrandRefresh(
              onRefresh: () async {
                ref.invalidate(repeatsProvider);
                await ref.read(repeatsProvider.future);
              },
              child: ListView.separated(
                padding: const EdgeInsets.all(AppTheme.gapLg),
                itemCount: value.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(height: AppTheme.gapSm),
                itemBuilder: (_, i) => RepeatPlanCard(plan: value[i]),
              ),
            ),
            AsyncError() => EmptyState(
              icon: Icons.cloud_off_rounded,
              title: tr("Couldn't load your regular bookings"),
              message: tr('Check your connection and try again.'),
              action: OutlinedButton(
                onPressed: () => ref.invalidate(repeatsProvider),
                child: Text(tr('Try again')),
              ),
            ),
            _ => const Padding(
              padding: EdgeInsets.all(AppTheme.gapLg),
              child: SkeletonCards(count: 2),
            ),
          },
        ),
      ),
    );
  }
}

/// One regular booking, with ways to skip, pause or stop it.
class RepeatPlanCard extends ConsumerStatefulWidget {
  const RepeatPlanCard({required this.plan, super.key});

  final RepeatPlan plan;

  @override
  ConsumerState<RepeatPlanCard> createState() => _RepeatPlanCardState();
}

class _RepeatPlanCardState extends ConsumerState<RepeatPlanCard> {
  var _busy = false;

  Future<void> _run(Future<void> Function(JobRepository jobs) action) async {
    setState(() => _busy = true);
    try {
      await action(ref.read(jobRepositoryProvider));
      ref.invalidate(repeatsProvider);
    } catch (error) {
      if (mounted) context.showError(error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _stop() async {
    final ok = await context.confirm(
      title: tr('Stop this regular booking?'),
      message: tr(
        'No more visits will be posted. Jobs already posted stay as they are.',
      ),
      action: tr('Stop'),
      destructive: true,
    );
    if (!ok) return;
    await _run((jobs) => jobs.deleteRepeat(widget.plan.id));
  }

  @override
  Widget build(BuildContext context) {
    final plan = widget.plan;
    final muted = context.text.bodySmall!.copyWith(
      color: context.palette.muted,
    );
    final next = friendlyDate(isoDate(plan.nextDate));
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const IconTile(icon: Icons.event_repeat_rounded),
              const SizedBox(width: AppTheme.gapMd),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      repeatTitle(ref, plan),
                      style: context.text.titleSmall,
                    ),
                    Text(repeatRhythm(plan), style: muted),
                  ],
                ),
              ),
              if (plan.paused)
                Pill(label: tr('Paused'), tone: Tone.warning)
              else
                Pill(label: tr('On'), tone: Tone.success),
            ],
          ),
          const SizedBox(height: AppTheme.gapMd),
          _Line(
            icon: Icons.event_rounded,
            text: plan.paused
                ? tr('Next visit {0}, once restarted', [next])
                : tr('Next visit {0}', [next]),
          ),
          if (plan.provider != null)
            _Line(
              icon: Icons.person_outline_rounded,
              text: tr('{0} is asked first', [plan.provider!.name]),
            ),
          if (plan.address.isNotEmpty)
            _Line(icon: Icons.place_outlined, text: plan.address),
          if (plan.pausedReason.isNotEmpty) ...[
            const SizedBox(height: AppTheme.gapSm),
            InfoBanner(
              tone: Tone.warning,
              icon: Icons.info_outline_rounded,
              title: tr("We couldn't post the last visit"),
              message: plan.pausedReason,
            ),
          ],
          const SizedBox(height: AppTheme.gapMd),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _busy
                      ? null
                      : () => _run(
                          (jobs) =>
                              jobs.pauseRepeat(plan.id, paused: !plan.paused),
                        ),
                  child: Text(
                    plan.paused ? tr('Restart') : tr('Pause'),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
              if (!plan.paused) ...[
                const SizedBox(width: AppTheme.gapSm),
                Expanded(
                  child: OutlinedButton(
                    onPressed: _busy
                        ? null
                        : () => _run((jobs) => jobs.skipRepeat(plan.id)),
                    child: Text(
                      tr('Skip next visit'),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: AppTheme.gapXs),
          Row(
            children: [
              if (plan.lastJobId != null)
                TextButton(
                  onPressed: () => context.push('/jobs/${plan.lastJobId}'),
                  child: Text(tr('Latest job')),
                ),
              const Spacer(),
              TextButton(
                onPressed: _busy ? null : _stop,
                style: TextButton.styleFrom(
                  foregroundColor: context.colors.error,
                ),
                child: Text(tr('Stop')),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: AppTheme.gapXs),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: context.palette.muted),
        const SizedBox(width: AppTheme.gapSm),
        Expanded(child: Text(text, style: context.text.bodySmall)),
      ],
    ),
  );
}

/// On a finished job: whether it repeats, or a button to make it repeat.
class RepeatJobRow extends ConsumerWidget {
  const RepeatJobRow({required this.job, super.key});

  final Job job;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plan = ref.watch(jobRepeatProvider(job.id));
    return switch (plan) {
      AsyncData(value: final p?) => Row(
        children: [
          Icon(
            Icons.event_repeat_rounded,
            size: 18,
            color: context.colors.primary,
          ),
          const SizedBox(width: AppTheme.gapSm),
          Expanded(
            child: Text(
              p.paused
                  ? tr('Regular booking paused')
                  : tr('Repeats: {0}. Next visit {1}.', [
                      repeatRhythm(p),
                      friendlyDate(isoDate(p.nextDate)),
                    ]),
              style: context.text.bodySmall,
            ),
          ),
          TextButton(
            onPressed: () => context.push('/repeats'),
            child: Text(tr('Manage')),
          ),
        ],
      ),
      AsyncData() => OutlinedButton.icon(
        onPressed: () => showRepeatSheet(context, job),
        icon: const Icon(Icons.event_repeat_rounded),
        label: Text(tr('Book this regularly')),
      ),
      _ => const SizedBox.shrink(),
    };
  }
}
