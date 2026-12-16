import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/tr.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/extensions/layout_extensions.dart';
import '../../../core/motion/effects.dart';
import '../../../core/motion/motion.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/photo.dart';
import '../../../core/widgets/site_scaffold.dart';
import '../../../core/widgets/ui.dart';
import '../../jobs/domain/categories.dart';
import '../data/catalog_repository.dart';
import '../domain/catalog.dart';
import 'catalog_widgets.dart';

class LandingPage extends ConsumerWidget {
  const LandingPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final catalog = ref.watch(catalogProvider).value ?? const [];
    return SiteScaffold(
      flushFooter: true,
      heroUnderHeader: true,
      children: [
        _Hero(catalog: catalog),
        _Section(
          eyebrow: tr('Services'),
          title: tr('What do you need help with?'),
          child: CardGrid(
            // Wide enough for four across, so eight categories fill two rows.
            minCardWidth: context.isWide ? 240 : 150,
            children: [
              for (final category in serviceCategories)
                CategoryTile(category: category),
            ],
          ),
        ),
        const _HowItWorks(),
        if (catalog.isNotEmpty)
          _Section(
            eyebrow: tr('Popular'),
            title: tr('Jobs people often need done'),
            action: TextButton(
              onPressed: () => context.push('/services'),
              child: Text(tr('See all')),
            ),
            child: CardGrid(
              minCardWidth: 260,
              children: [
                for (final service in catalog.popularVariety.take(4))
                  ServiceCard(service: service),
              ],
            ),
          ),
        const _SafePayment(),
        const _Places(),
        const _ProviderBand(),
        const _Faq(),
        const SizedBox(height: 64),
        const _MountainCta(),
      ],
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({
    required this.title,
    required this.child,
    this.eyebrow,
    this.action,
  });

  final String title;
  final Widget child;
  final String? eyebrow;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(top: context.isWide ? 72 : AppTheme.gapXxl + 8),
      // The page list builds sections as they scroll near, so each one rises
      // into view as the reader reaches it.
      child: PageWidth(
        child: Reveal(
          offset: 36,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (eyebrow != null) _Eyebrow(eyebrow!),
              Row(
                children: [
                  Expanded(
                    child: Text(title, style: context.text.headlineMedium),
                  ),
                  ?action,
                ],
              ),
              const SizedBox(height: AppTheme.gapLg + 4),
              child,
            ],
          ),
        ),
      ),
    );
  }
}

class _Eyebrow extends StatelessWidget {
  const _Eyebrow(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppTheme.gapXs),
      child: Text(
        text.toUpperCase(),
        style: context.text.labelMedium!.copyWith(
          color: context.colors.secondary,
          letterSpacing: appLanguage == AppLanguage.english ? 1.2 : 0,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.catalog});

  final List<CatalogCategory> catalog;

  @override
  Widget build(BuildContext context) {
    final wide = context.isWide;
    // The sweep runs up behind the floating header, so leave room for it.
    final inset = SiteScaffold.headerInset(context);
    // On computers the words sit right on the brand sweep, so they are white.
    // On phones they sit on a white panel below the photo.
    final Color? ink = wide ? Colors.white : null;
    final copy = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      // Each line rises in just after the one before it.
      children: [
        Reveal(child: _HeroEyebrow(onBrand: wide)),
        const SizedBox(height: AppTheme.gapLg),
        Reveal(
          index: 1,
          offset: 30,
          child: Text(
            tr('Fair quotes from local experts.'),
            style:
                (wide ? context.text.displaySmall : context.text.headlineLarge)!
                    .copyWith(
                      fontSize: wide ? 54 : null,
                      height: 1.04,
                      letterSpacing: appLanguage == AppLanguage.english
                          ? -1.2
                          : 0,
                      color: ink,
                    ),
          ),
        ),
        const SizedBox(height: AppTheme.gapMd + 2),
        Reveal(
          index: 2,
          child: Text(
            tr(
              'Tell us the problem. Nearby providers compete for the job, and '
              'your payment stays on hold until the work is done.',
            ),
            style: context.text.bodyLarge!.copyWith(
              color: ink?.withValues(alpha: 0.86) ?? context.palette.muted,
              fontSize: wide ? 18 : null,
            ),
          ),
        ),
        const SizedBox(height: AppTheme.gapXl),
        Reveal(
          index: 3,
          child: _HeroSearch(catalog: catalog, onBrand: wide),
        ),
        const SizedBox(height: AppTheme.gapXl),
        Reveal(index: 4, child: _Promises(onBrand: wide)),
      ],
    );

    final photoAlt = tr(
      'A Subidha360 provider welcomed at a carved door in Lalitpur',
    );
    if (wide) {
      // On computers the photo has its own frame, so no card covers the
      // people in it, however wide the window is.
      return DecoratedBox(
        decoration: BoxDecoration(gradient: context.palette.hero),
        child: Column(
          children: [
            Padding(
              padding: EdgeInsets.only(top: inset + 48, bottom: AppTheme.gapXl),
              child: PageWidth(
                child: Row(
                  // The headline starts level with the photo, not floating
                  // halfway down the hanging card.
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 11,
                      child: Padding(
                        padding: const EdgeInsets.only(top: AppTheme.gapXl),
                        child: copy,
                      ),
                    ),
                    const SizedBox(width: 56),
                    Expanded(
                      flex: 10,
                      child: Padding(
                        // Room for the bids card to hang off the frame's corner.
                        padding: const EdgeInsets.only(bottom: 150),
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(28),
                              child: AspectRatio(
                                aspectRatio: 1.4,
                                child: KenBurns(
                                  zoom: 0.06,
                                  child: AppPhoto(
                                    Photos.homeVisit,
                                    alt: photoAlt,
                                    // Keeps both the customer and the provider.
                                    alignment: const Alignment(-0.1, -0.2),
                                  ),
                                ),
                              ),
                            ),
                            // Inside the frame's left edge, so it keeps clear of
                            // the search box.
                            const Positioned(
                              left: AppTheme.gapXl,
                              bottom: -150,
                              width: 360,
                              child: _BidPreview(),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppTheme.gapSm),
            const _HeroSkyline(height: 110),
          ],
        ),
      );
    }
    return Container(
      constraints: BoxConstraints(minHeight: 520 + inset),
      // The brand sweep shows around the white panel under the photo.
      decoration: BoxDecoration(gradient: context.palette.hero),
      child: Stack(
        children: [
          Positioned(
            top: inset,
            left: 0,
            right: 0,
            // On phones the photo is its own block, so the panel below
            // doesn't hide the people in it.
            height: 300,
            child: KenBurns(
              zoom: 0.06,
              child: AppPhoto(
                Photos.homeVisit,
                alt: photoAlt,
                alignment: const Alignment(0.2, -0.3),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.only(top: inset + 244, bottom: 80),
            child: PageWidth(child: PhotoPanel(child: copy)),
          ),
          const Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: _HeroSkyline(height: 70),
          ),
        ],
      ),
    );
  }
}

/// The hero ends in the Himalaya, in the colour of the page below, so the
/// brand sweep gives way to the page instead of stopping in a straight line.
class _HeroSkyline extends StatelessWidget {
  const _HeroSkyline({required this.height});

  final double height;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      // Overlaps the page by a pixel, so no seam shows where they meet.
      child: Transform.translate(
        offset: const Offset(0, 1),
        child: SizedBox(
          height: height,
          width: double.infinity,
          child: CustomPaint(painter: _RangePainter(context.palette.page)),
        ),
      ),
    );
  }
}

/// Three ranges for depth: a faint far one catching the light, a middle one
/// half dissolved into the page, and the near one in the page colour.
class _RangePainter extends CustomPainter {
  const _RangePainter(this.page);

  final Color page;

  // Peaks as (x, height) fractions, drawn from the Annapurna and Langtang
  // outlines and simplified, so they read as real mountains, not a zigzag.
  static const _far = [
    (0.0, 0.50),
    (0.04, 0.58),
    (0.07, 0.54),
    (0.11, 0.70),
    (0.13, 0.66),
    (0.17, 0.82),
    (0.20, 0.74),
    (0.23, 0.78),
    (0.27, 0.62),
    (0.31, 0.68),
    (0.35, 0.60),
    (0.40, 0.76),
    (0.43, 0.88),
    (0.45, 1.00),
    (0.48, 0.86),
    (0.52, 0.80),
    (0.55, 0.70),
    (0.60, 0.64),
    (0.64, 0.72),
    (0.68, 0.84),
    (0.71, 0.78),
    (0.75, 0.66),
    (0.80, 0.70),
    (0.84, 0.62),
    (0.89, 0.74),
    (0.93, 0.66),
    (0.97, 0.58),
    (1.0, 0.54),
  ];
  static const _mid = [
    (0.0, 0.34),
    (0.05, 0.42),
    (0.09, 0.36),
    (0.14, 0.50),
    (0.18, 0.44),
    (0.24, 0.36),
    (0.29, 0.46),
    (0.33, 0.40),
    (0.38, 0.30),
    (0.44, 0.38),
    (0.50, 0.48),
    (0.55, 0.40),
    (0.61, 0.34),
    (0.66, 0.44),
    (0.72, 0.52),
    (0.77, 0.42),
    (0.82, 0.36),
    (0.88, 0.46),
    (0.94, 0.38),
    (1.0, 0.42),
  ];
  static const _near = [
    (0.0, 0.18),
    (0.08, 0.24),
    (0.16, 0.16),
    (0.26, 0.22),
    (0.36, 0.14),
    (0.47, 0.20),
    (0.58, 0.12),
    (0.69, 0.21),
    (0.80, 0.15),
    (0.91, 0.22),
    (1.0, 0.16),
  ];

  Path _ridge(Size size, List<(double, double)> points) {
    final path = Path()..moveTo(0, size.height);
    for (final (x, y) in points) {
      path.lineTo(x * size.width, size.height * (1 - y));
    }
    return path
      ..lineTo(size.width, size.height)
      ..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..drawPath(
        _ridge(size, _far),
        Paint()..color = Colors.white.withValues(alpha: 0.07),
      )
      ..drawPath(
        _ridge(size, _mid),
        Paint()..color = page.withValues(alpha: 0.28),
      )
      ..drawPath(_ridge(size, _near), Paint()..color = page);
  }

  @override
  bool shouldRepaint(_RangePainter old) => old.page != page;
}

/// Search that takes the person's own words, not a category name.
class _HeroSearch extends StatefulWidget {
  const _HeroSearch({required this.catalog, this.onBrand = false});

  final List<CatalogCategory> catalog;

  /// Sits on the brand sweep, so the example chips are frosted white.
  final bool onBrand;

  @override
  State<_HeroSearch> createState() => _HeroSearchState();
}

class _HeroSearchState extends State<_HeroSearch> {
  static const _examples = [
    'Leaking tap',
    'Power keeps tripping',
    'Deep clean',
    'AC not cooling',
    'Slow laptop',
  ];

  final _query = TextEditingController();

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  void _search(String text) {
    final query = text.trim();
    if (query.isEmpty) return;
    context.push(
      Uri(path: '/services', queryParameters: {'q': query}).toString(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final matches = widget.catalog.search(_query.text).take(4).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Material(
          borderRadius: BorderRadius.circular(AppTheme.radiusMd),
          child: TextField(
            controller: _query,
            textInputAction: TextInputAction.search,
            style: context.text.bodyLarge,
            decoration: InputDecoration(
              // Types out real examples, so people see what they can ask.
              hint: Semantics(
                label: tr('What needs fixing?'),
                excludeSemantics: true,
                child: TypewriterText(
                  phrases: [for (final e in _examples) tr(e)],
                  prefix: '${tr('Try')}: ',
                  builder: (context, text) => Text(
                    _query.text.isEmpty && Motion.looping(context)
                        ? text
                        : tr('What needs fixing?'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.bodyLarge!.copyWith(
                      color: context.palette.muted,
                    ),
                  ),
                ),
              ),
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: Padding(
                padding: const EdgeInsets.all(6),
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(88, 44),
                  ),
                  onPressed: () => _search(_query.text),
                  child: Text(tr('Search')),
                ),
              ),
            ),
            onChanged: (_) => setState(() {}),
            onSubmitted: _search,
          ),
        ),
        if (matches.isNotEmpty) ...[
          const SizedBox(height: AppTheme.gapSm),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (final service in matches)
                  ListTile(
                    leading: PhotoThumb(
                      categoryOf(service.categoryId).photo,
                      size: 40,
                      alignment: categoryOf(service.categoryId).focus,
                    ),
                    title: Text(
                      service.displayName,
                      style: context.text.titleSmall,
                    ),
                    onTap: () => context.push('/service/${service.id}'),
                  ),
              ],
            ),
          ),
        ],
        const SizedBox(height: AppTheme.gapMd),
        // A quiet line of real searches, rather than a cloud of chips that
        // competes with the search box.
        Builder(
          builder: (context) {
            final base = widget.onBrand
                ? Colors.white
                : context.colors.onSurface;
            final soft = widget.onBrand
                ? Colors.white.withValues(alpha: 0.72)
                : context.palette.muted;
            final style = context.text.bodySmall!.copyWith(fontSize: 13.5);
            return Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              runSpacing: 2,
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: AppTheme.gapSm),
                  child: Text(
                    tr('Popular'),
                    style: style.copyWith(
                      color: soft,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                // Each link carries its separator, so a line never starts
                // with a dot.
                for (final (i, example) in _examples.take(4).indexed)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _QuietLink(
                        tr(example),
                        style: style.copyWith(color: base),
                        onTap: () => _search(example),
                      ),
                      if (i < 3)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: Text('·', style: style.copyWith(color: soft)),
                        ),
                    ],
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

/// Text that underlines under a mouse: a link, not a button.
class _QuietLink extends StatefulWidget {
  const _QuietLink(this.label, {required this.style, required this.onTap});

  final String label;
  final TextStyle style;
  final VoidCallback onTap;

  @override
  State<_QuietLink> createState() => _QuietLinkState();
}

class _QuietLinkState extends State<_QuietLink> {
  var _hover = false;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      link: true,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: GestureDetector(
          onTap: widget.onTap,
          child: Padding(
            // A comfortable target without visible padding.
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Text(
              widget.label,
              style: widget.style.copyWith(
                fontWeight: FontWeight.w600,
                decoration: TextDecoration.underline,
                decorationColor: widget.style.color!.withValues(
                  alpha: _hover ? 0.9 : 0.35,
                ),
                decorationThickness: 1.4,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The small line above the headline: a marigold rule and a short label,
/// in place of a badge.
class _HeroEyebrow extends StatelessWidget {
  const _HeroEyebrow({required this.onBrand});

  final bool onBrand;

  @override
  Widget build(BuildContext context) {
    final colour = onBrand
        ? Colors.white.withValues(alpha: 0.86)
        : context.colors.secondary;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 22,
          height: 2,
          decoration: BoxDecoration(
            color: AppTheme.marigold,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: AppTheme.gapSm + 2),
        Text(
          appLanguage == AppLanguage.english
              ? tr('Built for homes in Nepal').toUpperCase()
              : tr('Built for homes in Nepal'),
          style: context.text.labelMedium!.copyWith(
            color: colour,
            fontWeight: FontWeight.w700,
            letterSpacing: appLanguage == AppLanguage.english ? 1.4 : 0,
          ),
        ),
      ],
    );
  }
}

/// Three things the service actually does, set as a quiet row of facts
/// rather than marketing badges.
class _Promises extends StatelessWidget {
  const _Promises({required this.onBrand});

  final bool onBrand;

  @override
  Widget build(BuildContext context) {
    final text = onBrand ? Colors.white : context.colors.onSurface;
    final icon = onBrand ? AppTheme.marigold : context.colors.secondary;
    Widget item(IconData glyph, String label) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(glyph, size: 18, color: icon),
        const SizedBox(width: AppTheme.gapSm),
        Text(
          label,
          style: context.text.labelLarge!.copyWith(
            color: text,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
    return Wrap(
      spacing: AppTheme.gapXl,
      runSpacing: AppTheme.gapMd,
      children: [
        item(Icons.verified_user_outlined, tr('ID-checked providers')),
        item(Icons.lock_outline_rounded, tr('Pay only when it is done')),
        item(Icons.replay_rounded, tr('30-day guarantee')),
      ],
    );
  }
}

/// Shows what comparing bids looks like. Labelled as an example because these
/// are not real providers.
class _BidPreview extends StatelessWidget {
  const _BidPreview();

  @override
  Widget build(BuildContext context) {
    Widget row(String who, String price, String detail, bool parts) => Padding(
      padding: const EdgeInsets.only(top: AppTheme.gapSm),
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppTheme.gapMd,
          vertical: 10,
        ),
        decoration: BoxDecoration(
          border: Border.all(color: context.palette.line),
          borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(price, style: context.text.titleMedium),
                  Text(
                    '$who · $detail',
                    style: context.text.bodySmall!.copyWith(
                      color: context.palette.muted,
                    ),
                  ),
                ],
              ),
            ),
            if (parts) Pill(label: tr('Parts included'), tone: Tone.success),
          ],
        ),
      ),
    );

    return ExcludeSemantics(
      child: Material(
        elevation: 10,
        shadowColor: Colors.black38,
        color: context.colors.surface,
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        child: Padding(
          padding: const EdgeInsets.all(AppTheme.gapLg + 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const PhotoThumb(Photos.plumbing, size: 44),
                  const SizedBox(width: AppTheme.gapMd),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          tr('Leaking kitchen tap'),
                          style: context.text.titleMedium,
                        ),
                        Text(
                          tr('Three bids to compare'),
                          style: context.text.bodySmall!.copyWith(
                            color: context.palette.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Pill(label: tr('Example'), tone: Tone.neutral),
                ],
              ),
              const SizedBox(height: AppTheme.gapXs),
              row(tr('Provider A'), tr('Rs 650'), tr('can come today'), true),
              row(
                tr('Provider B'),
                tr('Rs 800'),
                tr('can come tomorrow'),
                true,
              ),
              row(tr('Provider C'), tr('Rs 500'), tr('parts extra'), false),
            ],
          ),
        ),
      ),
    );
  }
}

class _HowItWorks extends StatelessWidget {
  const _HowItWorks();

  static const _steps = [
    ('Describe the job', 'Pick a service, choose a time, and tell us where.'),
    (
      'Compare bids',
      'Nearby providers send prices. See ratings and what is included.',
    ),
    (
      'Pay safely',
      'Accept one bid. Your payment stays on hold, not with the provider.',
    ),
    (
      'Confirm and rate',
      'Once you confirm the work is done, the payment is released.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final wide = context.isWide;
    final steps = [
      for (var i = 0; i < _steps.length; i++)
        _Step(
          number: i + 1,
          title: tr(_steps[i].$1),
          body: tr(_steps[i].$2),
          last: i == _steps.length - 1,
          horizontal: wide,
        ),
    ];
    return Container(
      margin: EdgeInsets.only(top: wide ? 72 : AppTheme.gapXxl + 8),
      padding: EdgeInsets.symmetric(vertical: wide ? 64 : AppTheme.gapXxl + 8),
      color: context.colors.surface,
      child: PageWidth(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Eyebrow(tr('How it works')),
            Text(
              tr('From problem to fixed, in four steps'),
              style: context.text.headlineMedium,
            ),
            const SizedBox(height: AppTheme.gapXxl),
            if (wide)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [for (final step in steps) Expanded(child: step)],
              )
            else
              ...steps,
          ],
        ),
      ),
    );
  }
}

/// One numbered stop on the line that joins the steps together.
class _Step extends StatelessWidget {
  const _Step({
    required this.number,
    required this.title,
    required this.body,
    required this.last,
    required this.horizontal,
  });

  final int number;
  final String title;
  final String body;
  final bool last;
  final bool horizontal;

  @override
  Widget build(BuildContext context) {
    final accent = context.colors.secondary;
    // A set numeral and a rule, as in print, rather than icon badges.
    final numeral = Text(
      number.toString().padLeft(2, '0'),
      style: context.text.displaySmall!.copyWith(
        color: accent,
        fontWeight: FontWeight.w300,
        fontSize: horizontal ? 44 : 34,
        height: 1,
        letterSpacing: -1,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: context.text.titleMedium),
        const SizedBox(height: AppTheme.gapXs + 2),
        Text(
          body,
          style: context.text.bodyMedium!.copyWith(
            color: context.palette.muted,
          ),
        ),
      ],
    );
    if (horizontal) {
      return Padding(
        padding: const EdgeInsets.only(right: AppTheme.gapXl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            numeral,
            const SizedBox(height: AppTheme.gapMd),
            // The rule runs on towards the next step.
            Row(
              children: [
                Container(width: 28, height: 2, color: accent),
                Expanded(
                  child: Container(height: 1, color: context.palette.line),
                ),
              ],
            ),
            const SizedBox(height: AppTheme.gapMd + 2),
            text,
          ],
        ),
      );
    }
    return Padding(
      padding: EdgeInsets.only(bottom: last ? 0 : AppTheme.gapXl),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 56, child: numeral),
          Expanded(child: text),
        ],
      ),
    );
  }
}

/// A photo beside a diagram of how the money moves.
class _SafePayment extends StatelessWidget {
  const _SafePayment();

  @override
  Widget build(BuildContext context) {
    final wide = context.isWide;
    final photo = ClipRRect(
      borderRadius: BorderRadius.circular(AppTheme.radiusLg),
      child: AspectRatio(
        aspectRatio: 4 / 3,
        child: AppPhoto(
          Photos.painting,
          alt: tr('A Subidha360 painter rolling paint onto a living room wall'),
        ),
      ),
    );
    final copy = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Eyebrow(tr('Peace of mind')),
        Text(
          tr('Pay when the work is done, not before'),
          style: context.text.headlineMedium,
        ),
        const SizedBox(height: AppTheme.gapSm),
        Text(
          tr(
            'Your money never goes straight to the provider. We hold it safely '
            'and release it once you confirm the job is finished.',
          ),
          style: context.text.bodyMedium!.copyWith(
            color: context.palette.muted,
          ),
        ),
        const SizedBox(height: AppTheme.gapLg),
        const _MoneyFlow(),
        const SizedBox(height: AppTheme.gapLg),
        Wrap(
          spacing: AppTheme.gapSm,
          runSpacing: AppTheme.gapSm,
          children: [
            Pill(
              label: tr('Every bid states parts'),
              tone: Tone.brand,
              icon: Icons.inventory_2_outlined,
            ),
            GestureDetector(
              onTap: () => context.push('/guarantee'),
              child: Pill(
                label: tr('30-day guarantee'),
                tone: Tone.success,
                icon: Icons.verified_user_outlined,
              ),
            ),
          ],
        ),
      ],
    );
    return Padding(
      padding: EdgeInsets.only(top: wide ? 72 : AppTheme.gapXxl + 8),
      child: PageWidth(
        child: wide
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(child: photo),
                  const SizedBox(width: 56),
                  Expanded(child: copy),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  photo,
                  const SizedBox(height: AppTheme.gapLg),
                  copy,
                ],
              ),
      ),
    );
  }
}

class _MoneyFlow extends StatelessWidget {
  const _MoneyFlow();

  @override
  Widget build(BuildContext context) {
    Widget stage(IconData icon, String label, Tone tone) => Expanded(
      child: Column(
        children: [
          IconTile(icon: icon, tone: tone, size: 52),
          const SizedBox(height: AppTheme.gapXs),
          Text(
            label,
            textAlign: TextAlign.center,
            style: context.text.labelMedium,
          ),
        ],
      ),
    );
    final arrow = Padding(
      padding: const EdgeInsets.only(bottom: AppTheme.gapLg),
      child: Icon(
        Icons.arrow_forward_rounded,
        color: context.palette.muted,
        size: 20,
      ),
    );
    return Semantics(
      label: tr('You pay, the money is held safely, then the provider is paid'),
      child: ExcludeSemantics(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            stage(
              Icons.account_balance_wallet_rounded,
              tr('You pay'),
              Tone.neutral,
            ),
            arrow,
            stage(Icons.lock_rounded, tr('Held safely'), Tone.warning),
            arrow,
            stage(Icons.handshake_rounded, tr('Provider paid'), Tone.success),
          ],
        ),
      ),
    );
  }
}

class _Places extends StatelessWidget {
  const _Places();

  @override
  Widget build(BuildContext context) {
    final places = [
      (Photos.kathmandu, tr('Kathmandu'), tr('Boudhanath')),
      (Photos.lalitpur, tr('Lalitpur'), tr('Patan Durbar Square')),
      (Photos.bhaktapur, tr('Bhaktapur'), tr('Nyatapola Temple')),
      (Photos.pokhara, tr('Pokhara'), tr('Phewa Lake')),
    ];
    return _Section(
      eyebrow: tr('Close to home'),
      title: tr('Help from your own neighbourhood'),
      child: CardGrid(
        minCardWidth: context.isWide ? 250 : 150,
        children: [
          for (final (photo, name, landmark) in places)
            PhotoTile(
              photo: photo,
              title: name,
              subtitle: landmark,
              aspectRatio: 0.82,
              onTap: () => context.push('/services'),
            ),
        ],
      ),
    );
  }
}

class _ProviderBand extends StatelessWidget {
  const _ProviderBand();

  @override
  Widget build(BuildContext context) {
    final wide = context.isWide;
    return Padding(
      padding: EdgeInsets.only(top: wide ? 72 : AppTheme.gapXxl + 8),
      child: PageWidth(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppTheme.radiusLg),
          child: Stack(
            children: [
              Positioned.fill(
                child: AppPhoto(
                  Photos.carpentry,
                  alt: tr('A Subidha360 carpenter fixing a wardrobe door'),
                ),
              ),
              Padding(
                padding: EdgeInsets.all(wide ? 48 : AppTheme.gapLg),
                child: PhotoPanel(
                  maxWidth: 520,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tr('Skilled with your hands?'),
                        style: context.text.headlineLarge,
                      ),
                      const SizedBox(height: AppTheme.gapSm),
                      Text(
                        tr(
                          'Choose the jobs you want, set your own price, and '
                          'get paid safely. Free to join, and you keep 90% '
                          'of every job.',
                        ),
                        style: context.text.bodyLarge!.copyWith(
                          color: context.palette.muted,
                        ),
                      ),
                      const SizedBox(height: AppTheme.gapLg + 4),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: AppTheme.marigold,
                          foregroundColor: AppTheme.onMarigold,
                          minimumSize: const Size(220, 54),
                        ),
                        onPressed: () => context.push('/become-provider'),
                        child: Text(tr('Become a provider')),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Faq extends StatelessWidget {
  const _Faq();

  @override
  Widget build(BuildContext context) {
    final items = [
      (
        tr('Does it cost anything to post a job?'),
        tr('No. Posting is free, and you only pay when you accept a bid.'),
      ),
      (
        tr('When is the provider paid?'),
        tr(
          'Your payment stays on hold after you accept a bid. It is released '
          'when you both confirm the job is finished. If only the provider '
          'confirms, it releases after 3 days unless you raise a dispute.',
        ),
      ),
      (
        tr('What if I change my mind?'),
        tr(
          'Before work starts you can cancel for a full refund. If you cancel '
          'after work has started, the payment is held for review and may be '
          'split with the provider.',
        ),
      ),
    ];
    return _Section(
      eyebrow: tr('Questions'),
      title: tr('Good to know'),
      child: AppCard(
        padding: EdgeInsets.zero,
        child: Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: Column(
            children: [
              for (var i = 0; i < items.length; i++) ...[
                if (i > 0) const Divider(),
                ExpansionTile(
                  title: Text(items[i].$1, style: context.text.titleSmall),
                  childrenPadding: const EdgeInsets.fromLTRB(
                    AppTheme.gapLg,
                    0,
                    AppTheme.gapLg,
                    AppTheme.gapLg,
                  ),
                  expandedAlignment: Alignment.centerLeft,
                  children: [
                    Text(
                      items[i].$2,
                      style: context.text.bodyMedium!.copyWith(
                        color: context.palette.muted,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// The closing call to action, set against the Annapurna range.
class _MountainCta extends StatelessWidget {
  const _MountainCta();

  @override
  Widget build(BuildContext context) {
    return PhotoBanner(
      photo: Photos.himalaya,
      minHeight: 340,
      alignment: const Alignment(0.3, 0.2),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          vertical: 72,
          horizontal: AppTheme.gapLg,
        ),
        child: PhotoPanel(
          maxWidth: 520,
          alignment: Alignment.center,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                tr('Got a job that needs doing?'),
                textAlign: TextAlign.center,
                style: context.text.headlineLarge,
              ),
              const SizedBox(height: AppTheme.gapSm),
              Text(
                tr("It's free to post, and bids come to you."),
                textAlign: TextAlign.center,
                style: context.text.bodyLarge!.copyWith(
                  color: context.palette.muted,
                ),
              ),
              const SizedBox(height: AppTheme.gapLg + 4),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppTheme.marigold,
                  foregroundColor: AppTheme.onMarigold,
                  minimumSize: const Size(200, 54),
                ),
                onPressed: () => context.push('/jobs/new'),
                child: Text(tr('Post a job')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
