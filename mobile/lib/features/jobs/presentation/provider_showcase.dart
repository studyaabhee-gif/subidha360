import 'package:flutter/material.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../core/l10n/tr.dart';
import '../../../core/motion/motion.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/nepal_graphics.dart';
import '../../../core/widgets/service_icons.dart';
import '../domain/provider_profile.dart';

/// A coloured band across the top of a provider's profile, in the colour of
/// their main service, with the mountains along its foot.
class ProviderCover extends StatelessWidget {
  const ProviderCover({required this.profile, this.photo, super.key});

  final PublicProfile profile;

  /// Their best work photo. Without one, the cover is their service colour.
  final Widget? photo;

  @override
  Widget build(BuildContext context) {
    final main = profile.categoryIds.firstOrNull ?? 0;
    final accent = serviceAccent(main);
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        child: SizedBox(
          height: photo == null ? 92 : 150,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (photo case final photo?) ...[
                photo,
                // Darkens the photo's foot, so the icons stay clear on it.
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.black.withValues(alpha: 0.05),
                        accent.withValues(alpha: 0.55),
                      ],
                    ),
                  ),
                ),
              ] else ...[
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [accent, Color.lerp(accent, Colors.black, 0.35)!],
                    ),
                  ),
                ),
                Align(
                  alignment: Alignment.bottomCenter,
                  child: HimalayaSkyline(
                    height: 44,
                    color: Colors.white.withValues(alpha: 0.22),
                    farColor: Colors.white.withValues(alpha: 0.12),
                  ),
                ),
              ],
              // Their services, drawn faintly along the right.
              Positioned(
                right: AppTheme.gapMd,
                top: AppTheme.gapMd,
                child: Row(
                  children: [
                    for (final id in profile.categoryIds.take(4))
                      Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: Container(
                          padding: const EdgeInsets.all(5),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.9),
                            borderRadius: BorderRadius.circular(
                              AppTheme.radiusSm,
                            ),
                          ),
                          child: ServiceGlyph(
                            categoryId: id,
                            size: 20,
                            tile: false,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// How many reviews gave each star rating, as bars that grow into place.
/// Counts only the reviews given, and says so when that is not all of them.
class RatingBars extends StatelessWidget {
  const RatingBars({required this.reviews, required this.total, super.key});

  final List<Review> reviews;

  /// How many reviews the provider has in all.
  final int total;

  @override
  Widget build(BuildContext context) {
    if (reviews.isEmpty) return const SizedBox.shrink();
    final counts = List.filled(5, 0);
    for (final r in reviews) {
      counts[(r.rating.clamp(1, 5)) - 1]++;
    }
    final most = counts.reduce((a, b) => a > b ? a : b);
    final muted = context.text.labelSmall!.copyWith(
      color: context.palette.muted,
    );
    return Semantics(
      label: [
        for (var star = 5; star >= 1; star--)
          tr('{0} stars: {1}', [star, counts[star - 1]]),
      ].join(', '),
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var star = 5; star >= 1; star--)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                children: [
                  SizedBox(width: 14, child: Text('$star', style: muted)),
                  Icon(
                    Icons.star_rounded,
                    size: 14,
                    color: context.colors.secondary,
                  ),
                  const SizedBox(width: AppTheme.gapSm),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(99),
                      child: SizedBox(
                        height: 8,
                        child: ColoredBox(
                          color: context.palette.line,
                          child: Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: TweenAnimationBuilder<double>(
                              tween: Tween(
                                begin: Motion.reduced(context) ? null : 0,
                                end: most == 0 ? 0 : counts[star - 1] / most,
                              ),
                              duration: Motion.slow + Motion.fast * (5 - star),
                              curve: Motion.curve,
                              builder: (_, t, _) => FractionallySizedBox(
                                widthFactor: t,
                                heightFactor: 1,
                                child: ColoredBox(
                                  color: context.colors.secondary,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppTheme.gapSm),
                  SizedBox(
                    width: 24,
                    child: Text(
                      '${counts[star - 1]}',
                      textAlign: TextAlign.end,
                      style: muted,
                    ),
                  ),
                ],
              ),
            ),
          if (reviews.length < total)
            Text(
              tr('From the latest {0} reviews.', [reviews.length]),
              style: muted,
            ),
        ],
      ),
    );
  }
}

/// Badges a provider has earned, worked out only from their real record:
/// jobs done, identity check, ratings, experience and what reviews praise.
List<(IconData, String)> achievementsFor(
  PublicProfile profile,
  List<Review> reviews,
) {
  final out = <(IconData, String)>[];
  if (profile.verified) {
    out.add((Icons.verified_user_rounded, tr('Identity checked')));
  }
  if (profile.policeChecked) {
    out.add((Icons.local_police_rounded, tr('Police checked')));
  }
  final done = profile.jobsCompleted;
  final milestone = [100, 50, 25, 10].where((m) => done >= m).firstOrNull;
  if (milestone != null) {
    out.add((
      Icons.workspace_premium_rounded,
      tr('{0}+ jobs done', [milestone]),
    ));
  }
  if (profile.reviewCount >= 5 && profile.rating >= 4.8) {
    out.add((Icons.star_rounded, tr('Top rated')));
  }
  if (profile.yearsExperience >= 5) {
    out.add((
      Icons.military_tech_rounded,
      tr('{0}+ years', [profile.yearsExperience >= 10 ? 10 : 5]),
    ));
  }
  // The thing reviews praise most, once at least three people have said it.
  final tags = <String, int>{};
  for (final r in reviews) {
    for (final t in r.tags) {
      tags[t] = (tags[t] ?? 0) + 1;
    }
  }
  final praised = tags.entries.where((e) => e.value >= 3).toList()
    ..sort((a, b) => b.value.compareTo(a.value));
  if (praised.isNotEmpty) {
    out.add((
      Icons.thumb_up_alt_rounded,
      tr('Often praised: {0}', [tr(praised.first.key)]),
    ));
  }
  return out;
}

/// The earned badges in a row of medals.
class Achievements extends StatelessWidget {
  const Achievements({required this.profile, required this.reviews, super.key});

  final PublicProfile profile;
  final List<Review> reviews;

  @override
  Widget build(BuildContext context) {
    final earned = achievementsFor(profile, reviews);
    if (earned.isEmpty) return const SizedBox.shrink();
    final gold = context.palette.tone(Tone.warning);
    return Wrap(
      spacing: AppTheme.gapSm,
      runSpacing: AppTheme.gapSm,
      children: [
        for (final (i, (icon, label)) in earned.indexed)
          Reveal(
            index: i,
            offset: 8,
            child: Container(
              padding: const EdgeInsets.fromLTRB(6, 5, 12, 5),
              decoration: BoxDecoration(
                color: gold.background,
                borderRadius: BorderRadius.circular(99),
                border: Border.all(
                  color: gold.foreground.withValues(alpha: 0.25),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: gold.foreground,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(icon, size: 13, color: gold.background),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    label,
                    style: context.text.labelMedium!.copyWith(
                      color: gold.foreground,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
