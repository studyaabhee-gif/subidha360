import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/tr.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/motion/motion.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/photo.dart';
import '../../../core/widgets/service_icons.dart';
import '../../../core/widgets/ui.dart';
import '../../jobs/domain/categories.dart';
import '../domain/catalog.dart';

/// Lays out equal-width cards that wrap to fit the available space.
class CardGrid extends StatelessWidget {
  const CardGrid({
    required this.children,
    required this.minCardWidth,
    this.gap = AppTheme.gapMd,
    super.key,
  });

  final List<Widget> children;
  final double minCardWidth;
  final double gap;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = ((constraints.maxWidth + gap) / (minCardWidth + gap))
            .floor()
            .clamp(1, 6);
        final width = (constraints.maxWidth - gap * (columns - 1)) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final child in children) SizedBox(width: width, child: child),
          ],
        );
      },
    );
  }
}

/// Services as rows between hairlines.
class ServiceRows extends StatelessWidget {
  const ServiceRows({required this.services, this.glyphs = false, super.key});

  final List<CatalogService> services;

  /// Whether each row starts with its category's mark, for a list that
  /// mixes categories.
  final bool glyphs;

  @override
  Widget build(BuildContext context) {
    final line = Divider(height: 1, color: context.palette.line);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        line,
        for (final service in services) ...[
          ServiceRow(service: service, glyph: glyphs),
          line,
        ],
      ],
    );
  }
}

/// A service's name and summary, how it is priced, and an arrow. The whole
/// row opens the service.
class ServiceRow extends StatefulWidget {
  const ServiceRow({required this.service, this.glyph = false, super.key});

  final CatalogService service;
  final bool glyph;

  @override
  State<ServiceRow> createState() => _ServiceRowState();
}

class _ServiceRowState extends State<ServiceRow> {
  var _hover = false;

  @override
  Widget build(BuildContext context) {
    final service = widget.service;
    // Moves only for people who have not asked for less motion.
    final lively = _hover && !Motion.reduced(context);
    // A fixed price can be booked at once; anything else is priced by bids.
    final fixed = service.fixedPricePaisa > 0;
    return InkWell(
      onTap: () => context.push('/service/${service.id}'),
      onHover: (hover) => setState(() => _hover = hover),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 64),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            vertical: AppTheme.gapMd + 2,
            horizontal: AppTheme.gapXs,
          ),
          child: Row(
            children: [
              if (widget.glyph) ...[
                ServiceGlyph(categoryId: service.categoryId, size: 38),
                const SizedBox(width: AppTheme.gapMd),
              ],
              Expanded(
                // The words nudge right under a mouse.
                child: AnimatedPadding(
                  duration: Motion.fast,
                  curve: Motion.curve,
                  padding: EdgeInsets.only(left: lively ? 6 : 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        service.displayName,
                        style: context.text.titleMedium,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        service.displaySummary,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: context.text.bodySmall!.copyWith(
                          color: context.palette.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: AppTheme.gapMd),
              Pill(
                label: fixed ? tr('Fixed price') : tr('Get bids'),
                tone: fixed ? Tone.brand : Tone.neutral,
                icon: fixed ? Icons.bolt_rounded : null,
              ),
              const SizedBox(width: AppTheme.gapMd),
              // The arrow leans towards where a click goes.
              AnimatedSlide(
                duration: Motion.fast,
                curve: Motion.curve,
                offset: lively ? const Offset(0.3, 0) : Offset.zero,
                child: Icon(
                  Icons.arrow_forward_rounded,
                  size: 18,
                  color: _hover
                      ? context.colors.primary
                      : context.palette.muted,
                ),
              ),
              const SizedBox(width: AppTheme.gapXs),
            ],
          ),
        ),
      ),
    );
  }
}

/// A service in a list, with a small photo so a page of similar services
/// doesn't repeat one large image.
class CompactServiceCard extends StatelessWidget {
  const CompactServiceCard({required this.service, super.key});

  final CatalogService service;

  @override
  Widget build(BuildContext context) {
    final category = categoryOf(service.categoryId);
    return HoverLift(
      child: AppCard(
        padding: const EdgeInsets.all(AppTheme.gapMd),
        onTap: () => context.push('/service/${service.id}'),
        child: Row(
          children: [
            PhotoThumb(category.photo, size: 84, alignment: category.focus),
            const SizedBox(width: AppTheme.gapMd),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    service.displayName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.titleSmall!.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    service.displaySummary,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.bodySmall!.copyWith(
                      color: context.palette.muted,
                    ),
                  ),
                  const SizedBox(height: AppTheme.gapXs),
                  const BookNowLabel(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The line at the foot of a service card that says what a click starts. It
/// shows on every service and never states a price: the service's own page
/// gives the fixed price, or asks for bids.
class BookNowLabel extends StatelessWidget {
  const BookNowLabel({super.key});

  @override
  Widget build(BuildContext context) {
    final brand = context.colors.primary;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.bolt_rounded, size: 16, color: brand),
        const SizedBox(width: 2),
        Flexible(
          child: Text(
            tr('Book now'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.text.labelMedium!.copyWith(color: brand),
          ),
        ),
      ],
    );
  }
}

class CategoryTile extends StatelessWidget {
  const CategoryTile({required this.category, this.description, super.key});

  final ServiceCategory category;

  /// A sentence about the category, shown over the photo under a mouse.
  final String? description;

  @override
  Widget build(BuildContext context) {
    return GlyphHover(
      child: PosterTile(
        photo: category.photo,
        alignment: category.focus,
        title: category.name,
        badge: ServiceGlyph(categoryId: category.id, size: 22, tile: false),
        detail: description,
        action: tr('View services'),
        onTap: () => context.push('/services/${category.slug}'),
      ),
    );
  }
}
