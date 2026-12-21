import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../core/extensions/money_extensions.dart';
import '../../../core/l10n/tr.dart';
import '../../../core/motion/effects.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/service_icons.dart';
import '../../../core/widgets/ui.dart';
import '../../auth/providers/auth_controller.dart';
import '../../catalog/data/catalog_repository.dart';
import '../../catalog/domain/catalog.dart';
import '../../catalog/presentation/catalog_widgets.dart';
import '../../chat/presentation/chat_widgets.dart';
import '../../chat/presentation/chats_screen.dart';
import '../../jobs/domain/categories.dart';
import '../../jobs/domain/job.dart';
import '../../jobs/domain/job_guidance.dart';
import '../../jobs/presentation/favorites_screen.dart';
import '../../jobs/presentation/provider_summary.dart';
import '../../jobs/providers/job_providers.dart';
import '../../notifications/data/notification_repository.dart';
import '../../wallet/data/wallet_repository.dart';
import 'dashboard_widgets.dart';

/// Jobs where the customer has something to do now.
bool needsSeeker(Job j) =>
    (j.status.isOpen && j.bidCount > 0) ||
    j.status == JobStatus.manualFallback ||
    j.seekerMustRespond;

/// The customer's home: start a job, see what needs doing, and get back to
/// what they use most.
class SeekerDashboard extends ConsumerWidget {
  const SeekerDashboard({required this.onOpenTab, super.key});

  /// Switches the home screen to another tab: 1 is My jobs, 2 is Wallet.
  final ValueChanged<int> onOpenTab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authControllerProvider).value;
    final jobs = ref.watch(myJobsProvider).value ?? const <Job>[];
    final active = jobs.where((j) => j.status.isActive).toList();
    final todo = active.where(needsSeeker).toList();
    final toReview = jobs
        .where((j) => j.status == JobStatus.completed && !j.reviewed)
        .take(3)
        .toList();
    final bookAgain = <int, Job>{};
    for (final j in jobs.where((j) => j.status == JobStatus.completed)) {
      bookAgain.putIfAbsent(j.categoryId, () => j);
    }
    final completed = jobs.where((j) => j.status == JobStatus.completed);
    final bidsWaiting = active
        .where((j) => j.status.isOpen)
        .fold(0, (sum, j) => sum + j.bidCount);
    final onHold = active.fold(0, (sum, j) => sum + j.escrowAmountPaisa);
    final loaded = ref.watch(myJobsProvider).hasValue;

    return DashboardLayout(
      onRefresh: () async {
        ref.invalidate(walletProvider);
        ref.invalidate(favoritesProvider);
        ref.invalidate(pastWorkProvider);
        ref.invalidate(inboxProvider);
        ref.invalidate(myJobsProvider);
        await ref.read(myJobsProvider.future);
      },
      header: _Header(name: user?.displayName ?? ''),
      main: [
        const UnreadChatsBanner(),
        StatRow(
          children: [
            StatBox(
              icon: Icons.assignment_outlined,
              label: tr('Active jobs'),
              value: loaded ? '${active.length}' : '…',
              onTap: () => onOpenTab(1),
            ),
            // One colour for all four: they are figures, not warnings.
            StatBox(
              icon: Icons.sell_outlined,
              label: tr('Bids to compare'),
              value: loaded ? '$bidsWaiting' : '…',
              onTap: () => onOpenTab(1),
            ),
            StatBox(
              icon: Icons.lock_outline_rounded,
              label: tr('Held for jobs'),
              value: loaded ? onHold.asRupeesShort : '…',
              onTap: () => onOpenTab(2),
            ),
            StatBox(
              icon: Icons.task_alt_rounded,
              label: tr('Jobs done'),
              value: loaded ? '${completed.length}' : '…',
              onTap: () => onOpenTab(1),
            ),
          ],
        ),
        if (active.isEmpty) const _Services(),
        // Shown only when there is something to do.
        if (todo.isNotEmpty || toReview.isNotEmpty)
          DashSection(
            title: tr('Needs your attention'),
            child: Column(
              children: [
                for (final j in todo) ActionRow(job: j, seeker: true),
                for (final j in toReview)
                  ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: AppTheme.gapLg,
                    ),
                    onTap: () => context.push('/jobs/${j.id}'),
                    leading: const IconTile(
                      icon: Icons.star_outline_rounded,
                      tone: Tone.warning,
                      size: 42,
                    ),
                    title: Text(
                      tr('Rate your provider'),
                      style: context.text.titleSmall,
                    ),
                    subtitle: Text(
                      j.description,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                  ),
                const SizedBox(height: AppTheme.gapSm),
              ],
            ),
          ),
        DashSection(
          title: active.isEmpty
              ? tr('Your jobs')
              : tr('Your jobs in progress ({0})', [active.length]),
          action: jobs.isEmpty ? null : tr('See all'),
          onAction: () => onOpenTab(1),
          child: active.isEmpty
              ? QuietNote(
                  tr('No jobs in progress. Pick a service above to start one.'),
                  icon: Icons.assignment_outlined,
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final j in active.take(3))
                      JobTrackerCard(job: j, seeker: true),
                    if (active.length > 3)
                      TextButton(
                        onPressed: () => onOpenTab(1),
                        child: Text(tr('{0} more jobs', [active.length - 3])),
                      ),
                  ],
                ),
        ),
        if (active.isNotEmpty) const _Services(),
        if (bookAgain.isNotEmpty)
          DashSection(
            title: tr('Book again'),
            child: Wrap(
              spacing: AppTheme.gapSm,
              runSpacing: AppTheme.gapSm,
              children: [
                for (final j in bookAgain.values.take(4))
                  ActionChip(
                    avatar: ServiceGlyph(
                      categoryId: j.categoryId,
                      size: 18,
                      tile: false,
                    ),
                    label: Text(categoryOf(j.categoryId).name),
                    onPressed: () => context.push('/jobs/new?repeat=${j.id}'),
                  ),
              ],
            ),
          ),
      ],
      side: [
        // Activity and payments have their own tabs, and visit times are on
        // each job card, so the home page keeps to what needs acting on.
        _WalletCard(onOpen: () => onOpenTab(2)),
        const _Favourites(),
        if (loaded && completed.isEmpty)
          DashSection(
            title: tr('How Subidha360 works'),
            child: NumberedSteps(
              steps: [
                (
                  tr('Post your job'),
                  tr('Say what needs fixing, where and when. It is free.'),
                ),
                (
                  tr('Compare bids'),
                  tr('Nearby providers send prices. See their ratings first.'),
                ),
                (
                  tr('Pay safely'),
                  tr('Your money is held, not paid, until the work is done.'),
                ),
                (
                  tr('Confirm and rate'),
                  tr('Release the payment when you are happy, then rate.'),
                ),
              ],
            ),
          ),
        _LinkCard(
          icon: Icons.verified_user_outlined,
          tone: Tone.success,
          title: tr('Our 30-day service guarantee'),
          message: tr('You can claim up to 30 days after a job is completed.'),
          onTap: () => context.push('/guarantee'),
        ),
        _LinkCard(
          icon: Icons.support_agent_outlined,
          title: tr('Need help?'),
          message: tr(
            'Write to our team about a job, a payment or your account.',
          ),
          onTap: () => context.push('/help'),
        ),
        if (!(user?.hasProviderProfile ?? true))
          _LinkCard(
            icon: Icons.handyman_rounded,
            tone: Tone.warning,
            title: tr('Earn with Subidha360'),
            message: tr('Become a provider and bid on jobs near you.'),
            onTap: () => context.push('/provider-setup'),
          ),
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    final first = name.trim().split(' ').first;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          first.isEmpty ? greeting() : '${greeting()}, $first',
          style: context.text.headlineMedium,
        ),
        const SizedBox(height: AppTheme.gapXs),
        Text(
          tr('What can we help you with today?'),
          style: context.text.bodyLarge!.copyWith(color: context.palette.muted),
        ),
        const SizedBox(height: AppTheme.gapLg),
        Wrap(
          spacing: AppTheme.gapMd,
          runSpacing: AppTheme.gapMd,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: TextField(
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: tr('Describe the problem, like "tap dripping"'),
                  prefixIcon: const Icon(Icons.search_rounded),
                ),
                onSubmitted: (text) {
                  if (text.trim().isEmpty) return;
                  context.push(
                    Uri(
                      path: '/services',
                      queryParameters: {'q': text.trim()},
                    ).toString(),
                  );
                },
              ),
            ),
            FilledButton.icon(
              style: FilledButton.styleFrom(minimumSize: const Size(0, 52)),
              onPressed: () => context.push('/jobs/new'),
              icon: const Icon(Icons.add_rounded),
              label: Text(tr('Post a job')),
            ),
          ],
        ),
      ],
    );
  }
}

/// Every service, so nothing is hidden off the edge of the screen. The same
/// poster tiles as the public home page.
class _Services extends ConsumerWidget {
  const _Services();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final catalog = ref.watch(catalogProvider).value ?? const [];
    return DashSection(
      title: tr('Services'),
      action: tr('Browse all'),
      onAction: () => context.push('/services'),
      child: LayoutBuilder(
        builder: (context, box) {
          final columns = box.maxWidth >= 560 ? 4 : 2;
          final gap = box.maxWidth >= 900 ? AppTheme.gapLg : AppTheme.gapMd;
          final width = (box.maxWidth - gap * (columns - 1)) / columns;
          return Wrap(
            spacing: gap,
            runSpacing: gap,
            children: [
              for (final c in serviceCategories)
                SizedBox(
                  width: width,
                  child: CategoryTile(
                    category: c,
                    description: catalog.categoryBySlug(c.slug)?.displayTagline,
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _WalletCard extends ConsumerWidget {
  const _WalletCard({required this.onOpen});

  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final balance = ref.watch(walletProvider).value?.balancePaisa;
    final on = context.palette.onSlab;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppTheme.gapLg),
      child: Material(
        color: context.palette.slab,
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onOpen,
          child: Ink(
            padding: const EdgeInsets.all(AppTheme.gapLg + 4),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tr('Wallet balance'),
                        style: TextStyle(color: on.withValues(alpha: 0.85)),
                      ),
                      const SizedBox(height: AppTheme.gapXs),
                      if (balance == null)
                        Text(
                          '…',
                          style: context.text.headlineSmall!.copyWith(
                            color: on,
                          ),
                        )
                      else
                        CountUp(
                          value: balance,
                          format: (v) => v.round().asRupees,
                          style: context.text.headlineSmall!.copyWith(
                            color: on,
                          ),
                        ),
                      const SizedBox(height: AppTheme.gapXs),
                      Text(
                        tr('Payments for jobs are held safely from here.'),
                        style: context.text.bodySmall!.copyWith(
                          color: on.withValues(alpha: 0.85),
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: on),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Favourites extends ConsumerWidget {
  const _Favourites();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rows = ref.watch(favoritesProvider).value ?? const [];
    final past = ref.watch(pastWorkProvider).value ?? const {};
    return DashSection(
      title: tr('Saved providers'),
      action: rows.isEmpty ? null : tr('See all'),
      onAction: () => context.push('/favorites'),
      child: rows.isEmpty
          ? QuietNote(
              tr(
                'Tap the bookmark on a provider you liked to message them '
                'or book them again.',
              ),
              icon: Icons.bookmark_border_rounded,
            )
          : Column(
              children: [
                for (final p in rows.take(3))
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    onTap: () => showProviderSheet(context, p.id),
                    leading: PersonAvatar(name: p.name, size: 40),
                    title: Text(p.name, style: context.text.titleSmall),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: tr('Message'),
                          onPressed: () =>
                              messageSavedProvider(context, ref, p.id),
                          icon: const Icon(Icons.chat_bubble_outline_rounded),
                        ),
                        TextButton(
                          onPressed: () =>
                              context.push(bookAgainPath(p.id, past[p.id])),
                          child: Text(
                            past[p.id] == null ? tr('Book') : tr('Book again'),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
    );
  }
}

class _LinkCard extends StatelessWidget {
  const _LinkCard({
    required this.icon,
    required this.title,
    required this.message,
    required this.onTap,
    this.tone = Tone.brand,
    super.key,
  });

  final IconData icon;
  final String title;
  final String message;
  final VoidCallback onTap;
  final Tone tone;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppTheme.gapLg),
      child: AppCard(
        onTap: onTap,
        child: Row(
          children: [
            IconTile(icon: icon, tone: tone),
            const SizedBox(width: AppTheme.gapMd),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: context.text.titleSmall),
                  Text(
                    message,
                    style: context.text.bodySmall!.copyWith(
                      color: context.palette.muted,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: context.palette.muted),
          ],
        ),
      ),
    );
  }
}

/// Shared with the provider dashboard.
class DashLinkCard extends _LinkCard {
  const DashLinkCard({
    required super.icon,
    required super.title,
    required super.message,
    required super.onTap,
    super.tone,
    super.key,
  });
}
