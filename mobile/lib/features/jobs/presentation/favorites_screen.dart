import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/widgets/brand_refresh.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/extensions/date_extensions.dart';
import '../../../core/l10n/tr.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ui.dart';
import '../../catalog/data/catalog_repository.dart';
import '../../catalog/domain/catalog.dart';
import '../../chat/data/chat_repository.dart';
import '../../chat/presentation/call.dart';
import '../../chat/presentation/chat_widgets.dart';
import '../data/job_repository.dart';
import '../domain/categories.dart';
import '../domain/past_work.dart';
import '../domain/provider_profile.dart';
import '../domain/repeat_plan.dart';
import '../providers/job_providers.dart';
import 'provider_summary.dart';

/// Saves a provider, or removes them from the saved list.
class FavoriteButton extends ConsumerStatefulWidget {
  const FavoriteButton({required this.providerId, super.key});

  final String providerId;

  @override
  ConsumerState<FavoriteButton> createState() => _FavoriteButtonState();
}

class _FavoriteButtonState extends ConsumerState<FavoriteButton> {
  var _busy = false;

  Future<void> _toggle(bool saved) async {
    setState(() => _busy = true);
    final jobs = ref.read(jobRepositoryProvider);
    try {
      if (saved) {
        await jobs.removeFavorite(widget.providerId);
      } else {
        await jobs.addFavorite(widget.providerId);
      }
      ref.invalidate(favoritesProvider);
      if (mounted) {
        context.showMessage(
          saved
              ? tr('Removed from your saved providers.')
              : tr('Saved. Find them under Saved providers.'),
        );
      }
    } catch (error) {
      if (mounted) context.showError(error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final rows = ref.watch(favoritesProvider).value ?? const <PublicProfile>[];
    final saved = rows.any((row) => row.id == widget.providerId);
    return IconButton(
      tooltip: saved ? tr('Remove from saved') : tr('Save provider'),
      onPressed: _busy ? null : () => _toggle(saved),
      icon: Icon(
        saved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
        color: saved ? context.colors.secondary : context.palette.muted,
      ),
    );
  }
}

/// Opens the customer's direct chat with a saved provider.
Future<void> messageSavedProvider(
  BuildContext context,
  WidgetRef ref,
  String providerId,
) async {
  try {
    final c = await ref.read(chatRepositoryProvider).startDirect(providerId);
    if (context.mounted) await context.push('/chats/${c.id}');
  } catch (error) {
    if (context.mounted) context.showError(error);
  }
}

/// Calls a saved provider through the app.
Future<void> callSavedProvider(
  BuildContext context,
  WidgetRef ref,
  String providerId,
) async {
  try {
    final c = await ref.read(chatRepositoryProvider).startDirect(providerId);
    if (context.mounted) await startCall(context, ref, c);
  } catch (error) {
    if (context.mounted) context.showError(error);
  }
}

/// Where a new job with this provider starts: a copy of the last one done
/// together, or a fresh request.
String bookAgainPath(String providerId, PastWork? past) => past == null
    ? '/jobs/new?provider=$providerId'
    : '/jobs/new?repeat=${past.lastJobId}&provider=$providerId';

/// What a customer has had done by a provider, such as
/// "2 jobs together · last: Plumbing · Leaking tap, 3 Nov".
String pastWorkLine(PastWork past, List<CatalogCategory>? catalog) {
  final service = past.serviceId.isEmpty
      ? null
      : catalog?.serviceById(past.serviceId)?.displayName;
  final what = service ?? categoryOf(past.categoryId).name;
  final count = past.jobs == 1
      ? tr('1 job together')
      : tr('{0} jobs together', [past.jobs]);
  return tr('{0} · last: {1}, {2}', [count, what, past.completedAt.shortDate]);
}

class FavoritesScreen extends ConsumerWidget {
  const FavoritesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final favorites = ref.watch(favoritesProvider);
    return Scaffold(
      appBar: AppBar(title: Text(tr('Saved providers'))),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: switch (favorites) {
            AsyncData(:final value) when value.isEmpty => EmptyState(
              icon: Icons.bookmark_border_rounded,
              title: tr('No saved providers yet'),
              message: tr(
                'Tap the bookmark on a provider you liked. You can then '
                'message or call them, and book them again in a few taps.',
              ),
            ),
            AsyncData(:final value) => BrandRefresh(
              onRefresh: () async {
                ref
                  ..invalidate(favoritesProvider)
                  ..invalidate(pastWorkProvider)
                  ..invalidate(savedStatusesProvider);
                await ref.read(favoritesProvider.future);
              },
              child: ListView.separated(
                padding: const EdgeInsets.all(AppTheme.gapLg),
                itemCount: value.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(height: AppTheme.gapSm),
                itemBuilder: (_, i) => SavedProviderCard(profile: value[i]),
              ),
            ),
            AsyncError() => EmptyState(
              icon: Icons.cloud_off_rounded,
              title: tr("Couldn't load your saved providers"),
              message: tr('Check your connection and try again.'),
              action: OutlinedButton(
                onPressed: () => ref.invalidate(favoritesProvider),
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

/// A saved provider with ways to reach them and book them.
class SavedProviderCard extends ConsumerWidget {
  const SavedProviderCard({required this.profile, super.key});

  final PublicProfile profile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final past = ref.watch(pastWorkProvider).value?[profile.id];
    final catalog = ref.watch(catalogProvider).value;
    return AppCard(
      onTap: () => showProviderSheet(context, profile.id),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              PersonAvatar(name: profile.name, size: 46),
              const SizedBox(width: AppTheme.gapMd),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            profile.name,
                            overflow: TextOverflow.ellipsis,
                            style: context.text.titleSmall,
                          ),
                        ),
                        ...trustBadges(profile),
                      ],
                    ),
                    RatingLabel(profile: profile),
                  ],
                ),
              ),
              FavoriteButton(providerId: profile.id),
            ],
          ),
          if (past != null) ...[
            const SizedBox(height: AppTheme.gapSm),
            Row(
              children: [
                Icon(
                  Icons.history_rounded,
                  size: 16,
                  color: context.palette.muted,
                ),
                const SizedBox(width: AppTheme.gapXs),
                Expanded(
                  child: Text(
                    pastWorkLine(past, catalog),
                    style: context.text.bodySmall!.copyWith(
                      color: context.palette.muted,
                    ),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: AppTheme.gapXs),
          SavedStateLine(providerId: profile.id),
          const SizedBox(height: AppTheme.gapMd),
          SavedProviderActions(providerId: profile.id, past: past),
        ],
      ),
    );
  }
}

/// Book again (or a new job), message and call: the row under a saved
/// provider.
class SavedProviderActions extends ConsumerWidget {
  const SavedProviderActions({required this.providerId, this.past, super.key});

  final String providerId;
  final PastWork? past;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Row(
      children: [
        Expanded(
          child: FilledButton.icon(
            onPressed: () => context.push(bookAgainPath(providerId, past)),
            icon: Icon(
              past == null ? Icons.add_task_rounded : Icons.replay_rounded,
            ),
            label: Text(past == null ? tr('New job') : tr('Book again')),
          ),
        ),
        const SizedBox(width: AppTheme.gapSm),
        IconButton.outlined(
          tooltip: tr('Message'),
          onPressed: () => messageSavedProvider(context, ref, providerId),
          icon: const Icon(Icons.chat_bubble_outline_rounded),
        ),
        const SizedBox(width: AppTheme.gapXs),
        IconButton.outlined(
          tooltip: tr('Call in the app'),
          onPressed: () => callSavedProvider(context, ref, providerId),
          icon: const Icon(Icons.call_outlined),
        ),
      ],
    );
  }
}

/// Whether a saved provider is free right now and, if not, a bell to be told
/// once when they are.
class SavedStateLine extends ConsumerStatefulWidget {
  const SavedStateLine({required this.providerId, super.key});

  final String providerId;

  @override
  ConsumerState<SavedStateLine> createState() => _SavedStateLineState();
}

class _SavedStateLineState extends ConsumerState<SavedStateLine> {
  var _busy = false;

  Future<void> _toggle(bool watching) async {
    setState(() => _busy = true);
    final jobs = ref.read(jobRepositoryProvider);
    try {
      if (watching) {
        await jobs.unwatchProvider(widget.providerId);
      } else {
        await jobs.watchProvider(widget.providerId);
      }
      ref.invalidate(savedStatusesProvider);
      if (mounted && !watching) {
        context.showMessage(
          tr("We'll send you a notification when they're free."),
        );
      }
    } catch (error) {
      ref.invalidate(savedStatusesProvider);
      if (mounted) context.showError(error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final status = ref.watch(savedStatusesProvider).value?[widget.providerId];
    if (status == null) return const SizedBox.shrink();
    final (label, color) = switch (status.state) {
      SavedState.free => (
        tr('Free now'),
        context.palette.tone(Tone.success).foreground,
      ),
      SavedState.busy => (
        tr('On a job right now'),
        context.palette.tone(Tone.warning).foreground,
      ),
      SavedState.away => (
        tr('Not taking jobs right now'),
        context.palette.muted,
      ),
    };
    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: AppTheme.gapSm),
        Expanded(child: Text(label, style: context.text.bodySmall)),
        if (status.state != SavedState.free)
          TextButton.icon(
            onPressed: _busy ? null : () => _toggle(status.watching),
            icon: Icon(
              status.watching
                  ? Icons.notifications_active_rounded
                  : Icons.notifications_none_rounded,
              size: 18,
            ),
            label: Text(
              status.watching ? tr("We'll tell you") : tr('Tell me when free'),
            ),
          ),
      ],
    );
  }
}
