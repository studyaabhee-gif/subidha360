import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/glass_sheet.dart';
import '../../provider/data/provider_api.dart';
import '../../provider/domain/provider_models.dart';
import '../../provider/presentation/availability_screen.dart';
import '../../provider/presentation/gallery_screen.dart';
import '../../provider/presentation/provider_widgets.dart';

import '../../../core/l10n/tr.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/extensions/date_extensions.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/motion/motion.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ui.dart';
import '../domain/provider_profile.dart';
import '../domain/repeat_plan.dart';
import '../providers/job_providers.dart';
import 'favorites_screen.dart';
import 'provider_showcase.dart';
import '../../chat/presentation/chat_widgets.dart';

/// "New" rather than a low score, because no rating isn't a bad rating.
class RatingLabel extends StatelessWidget {
  const RatingLabel({required this.profile, super.key});

  final PublicProfile profile;

  @override
  Widget build(BuildContext context) {
    final muted = context.text.bodySmall!.copyWith(
      color: context.palette.muted,
    );
    if (!profile.hasRating) return Text(tr('New on Subidha360'), style: muted);
    final rank = ProviderRank.parse(profile.rank);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (rank != null) ...[
          Flexible(child: RankTag(rank: rank)),
          const SizedBox(width: AppTheme.gapSm),
        ],
        Icon(Icons.star_rounded, size: 16, color: context.colors.secondary),
        const SizedBox(width: 2),
        Text(
          profile.rating.toStringAsFixed(1),
          style: context.text.labelMedium,
        ),
        const SizedBox(width: AppTheme.gapXs),
        Flexible(
          child: Text(
            tr('({0}) · {1} jobs', [
              profile.reviewCount,
              profile.jobsCompleted,
            ]),
            overflow: TextOverflow.ellipsis,
            style: muted,
          ),
        ),
      ],
    );
  }
}

/// New, Trusted or Top rated, from the provider's record. The tooltip says
/// what earns it.
class RankTag extends StatelessWidget {
  const RankTag({required this.rank, super.key});

  final ProviderRank rank;

  @override
  Widget build(BuildContext context) {
    final (icon, color) = switch (rank) {
      ProviderRank.topRated => (
        Icons.workspace_premium_rounded,
        context.colors.secondary,
      ),
      ProviderRank.trusted => (Icons.handshake_rounded, context.colors.primary),
      ProviderRank.newcomer => (Icons.eco_rounded, context.palette.muted),
    };
    return Tooltip(
      message: rank.meaning,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: color),
          const SizedBox(width: 2),
          Flexible(
            child: Text(
              rank.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.text.labelMedium!.copyWith(color: color),
            ),
          ),
        ],
      ),
    );
  }
}

class VerifiedBadge extends StatelessWidget {
  const VerifiedBadge({super.key});

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tr('Identity checked by Subidha360'),
    // A glint of light passes over the badge now and then.
    child: ShineSweep(
      child: Icon(
        Icons.verified_rounded,
        size: 18,
        color: context.colors.primary,
        semanticLabel: tr('Verified'),
      ),
    ),
  );
}

/// Shown next to the Verified badge while the provider's police report is
/// less than a year old.
class PoliceBadge extends StatelessWidget {
  const PoliceBadge({super.key});

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tr('Police report checked by Subidha360 this year'),
    child: Icon(
      Icons.local_police_rounded,
      size: 18,
      color: context.colors.primary,
      semanticLabel: tr('Police checked'),
    ),
  );
}

/// The Verified badge, and the police badge while it is current, each with
/// a small gap before it, for the end of a name row.
List<Widget> trustBadges(PublicProfile p) => [
  if (p.verified) ...const [SizedBox(width: AppTheme.gapXs), VerifiedBadge()],
  if (p.policeChecked) ...const [
    SizedBox(width: AppTheme.gapXs),
    PoliceBadge(),
  ],
];

/// Opens a provider's profile and recent reviews.
void showProviderSheet(BuildContext context, String providerId) {
  showGlassSheet<void>(
    context: context,
    isScrollControlled: true,
    constraints: const BoxConstraints(maxWidth: 560),
    builder: (_) => _ProviderSheet(providerId: providerId),
  );
}

class _ProviderSheet extends ConsumerWidget {
  const _ProviderSheet({required this.providerId});

  final String providerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(providerDetailProvider(providerId));
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.65,
      maxChildSize: 0.92,
      builder: (context, controller) => switch (detail) {
        AsyncData(value: (final profile, final reviews)) => ListView(
          controller: controller,
          padding: const EdgeInsets.fromLTRB(
            AppTheme.gapXl,
            0,
            AppTheme.gapXl,
            AppTheme.gapXl,
          ),
          children: [
            // The photo sits over the bottom edge of the cover.
            Stack(
              clipBehavior: Clip.none,
              children: [
                Padding(
                  padding: const EdgeInsets.only(bottom: 38),
                  child: ProviderCover(
                    profile: profile,
                    photo: _coverPhoto(ref, providerId),
                  ),
                ),
                Positioned(
                  left: AppTheme.gapMd,
                  bottom: 0,
                  child: Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: context.colors.surface,
                      shape: BoxShape.circle,
                    ),
                    child: PersonAvatar(name: profile.name, size: 66),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppTheme.gapSm),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              profile.name,
                              style: context.text.titleLarge,
                            ),
                          ),
                          ...trustBadges(profile),
                        ],
                      ),
                      RatingLabel(profile: profile),
                    ],
                  ),
                ),
                FavoriteButton(providerId: providerId),
              ],
            ),
            const SizedBox(height: AppTheme.gapMd),
            Achievements(profile: profile, reviews: reviews),
            if (profile.yearsExperience > 0) ...[
              const SizedBox(height: AppTheme.gapMd),
              Text(tr('{0} years of experience', [profile.yearsExperience])),
            ],
            if (profile.bio.isNotEmpty) ...[
              const SizedBox(height: AppTheme.gapSm),
              Text(profile.bio, style: context.text.bodyMedium),
            ],
            const SizedBox(height: AppTheme.gapMd),
            Row(
              children: [
                Icon(
                  Icons.event_available_outlined,
                  size: 18,
                  color: context.palette.muted,
                ),
                const SizedBox(width: AppTheme.gapSm),
                Expanded(
                  child: Text(
                    availabilitySummary(
                      profile.availability == null
                          ? null
                          : Availability.fromJson(profile.availability!),
                    ),
                    style: context.text.bodySmall,
                  ),
                ),
              ],
            ),
            _SavedActions(providerId: providerId),
            _PastWork(providerId: providerId),
            const SizedBox(height: AppTheme.gapXl),
            SectionTitle(tr('Reviews'), trailing: '${profile.reviewCount}'),
            RatingBars(reviews: reviews, total: profile.reviewCount),
            const SizedBox(height: AppTheme.gapLg),
            if (reviews.isEmpty)
              Text(
                tr('No reviews yet.'),
                style: context.text.bodyMedium!.copyWith(
                  color: context.palette.muted,
                ),
              ),
            for (final review in reviews) _ReviewTile(review: review),
          ],
        ),
        AsyncError(:final error) => Padding(
          padding: const EdgeInsets.all(AppTheme.gapXl),
          child: Text(ApiException.from(error).message),
        ),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}

class _ReviewTile extends StatelessWidget {
  const _ReviewTile({required this.review});

  final Review review;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppTheme.gapLg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              for (var i = 0; i < 5; i++)
                Icon(
                  i < review.rating
                      ? Icons.star_rounded
                      : Icons.star_outline_rounded,
                  size: 16,
                  color: context.colors.secondary,
                ),
              const SizedBox(width: AppTheme.gapSm),
              Text(
                review.createdAt.timeAgo(),
                style: context.text.bodySmall!.copyWith(
                  color: context.palette.muted,
                ),
              ),
            ],
          ),
          if (review.comment.isNotEmpty) ...[
            const SizedBox(height: AppTheme.gapXs),
            Text(review.comment, style: context.text.bodyMedium),
          ],
          if (review.tags.isNotEmpty) ...[
            const SizedBox(height: AppTheme.gapXs),
            Wrap(
              spacing: AppTheme.gapXs,
              runSpacing: AppTheme.gapXs,
              children: [
                for (final tag in review.tags)
                  Pill(
                    label: tr(tag),
                    tone: Tone.success,
                    icon: Icons.thumb_up_alt_outlined,
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Message, call and book, once the customer has saved this provider.
class _SavedActions extends ConsumerWidget {
  const _SavedActions({required this.providerId});

  final String providerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final saved = (ref.watch(favoritesProvider).value ?? const []).any(
      (p) => p.id == providerId,
    );
    if (!saved) return const SizedBox.shrink();
    final past = ref.watch(pastWorkProvider).value?[providerId];
    return Padding(
      padding: const EdgeInsets.only(top: AppTheme.gapLg),
      child: SavedProviderActions(providerId: providerId, past: past),
    );
  }
}

/// Up to six photos of the provider's past work, when they have any.
class _PastWork extends ConsumerWidget {
  const _PastWork({required this.providerId});

  final String providerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final photos = ref.watch(galleryProvider(providerId)).value ?? const [];
    if (photos.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: AppTheme.gapXl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(tr('Past work'), trailing: '${photos.length}'),
          GalleryGrid(providerId: providerId, photos: photos, limit: 6),
        ],
      ),
    );
  }
}

/// A provider's best work for their cover: an "after" photo if they have
/// one, otherwise their newest photo.
Widget? _coverPhoto(WidgetRef ref, String providerId) {
  final photos = ref.watch(galleryProvider(providerId)).value ?? const [];
  final best =
      photos.where((p) => p.before != null).firstOrNull ?? photos.firstOrNull;
  if (best == null) return null;
  return BytesImage(
    bytes: ref.watch(galleryPhotoProvider((providerId, best.id))),
  );
}
