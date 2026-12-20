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
        _Section(title: tr("What's gone wrong?"), child: const _CategoryList()),
        const _HowItWorks(),
        if (catalog.isNotEmpty)
          _Section(
            title: tr('What people book most'),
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
  const _Section({required this.title, required this.child, this.action});

  final String title;
  final Widget child;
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

/// The services as a plain list of what each one covers, in two columns on
/// computers: easier to scan than a wall of photo cards.
class _CategoryList extends StatelessWidget {
  const _CategoryList();

  static const _covers = {
    'plumbing': 'Leaking taps, blocked drains, water pumps and tank cleaning',
    'electrical': 'Power cuts in one room, fans and lights, inverters, wiring',
    'cleaning': 'Deep cleans before moving in or out, bathrooms, sofas',
    'carpentry': 'Doors that stick, broken locks, furniture repair',
    'painting': 'Single rooms or whole flats, damp and seepage',
    'appliances': 'Washing machines, fridges, geysers, AC servicing',
    'computer': 'Slow laptops, Wi-Fi that drops, printers',
    'pest-control': 'Cockroaches, ants, termites, bed bugs',
  };

  @override
  Widget build(BuildContext context) {
    final columns = context.isWide ? 2 : 1;
    return LayoutBuilder(
      builder: (context, box) {
        const gap = 48.0;
        final width = (box.maxWidth - gap * (columns - 1)) / columns;
        return Wrap(
          spacing: gap,
          children: [
            for (final category in serviceCategories)
              SizedBox(
                width: width,
                child: _CategoryRow(
                  category: category,
                  covers: tr(_covers[category.slug] ?? ''),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _CategoryRow extends StatelessWidget {
  const _CategoryRow({required this.category, required this.covers});

  final ServiceCategory category;
  final String covers;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: context.palette.line)),
      ),
      child: InkWell(
        onTap: () => context.push('/services/${category.slug}'),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppTheme.gapLg),
          child: Row(
            children: [
              Icon(category.icon, size: 22, color: context.colors.secondary),
              const SizedBox(width: AppTheme.gapLg),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(category.name, style: context.text.titleMedium),
                    const SizedBox(height: 2),
                    Text(
                      covers,
                      style: context.text.bodyMedium!.copyWith(
                        color: context.palette.muted,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.arrow_forward_rounded,
                size: 18,
                color: context.palette.muted,
              ),
            ],
          ),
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
        Reveal(
          offset: 30,
          child: Text(
            tr('Get a price before anyone picks up a tool.'),
            style:
                (wide ? context.text.displaySmall : context.text.headlineLarge)!
                    .copyWith(
                      fontSize: wide ? 48 : null,
                      height: 1.1,
                      letterSpacing: appLanguage == AppLanguage.english
                          ? -0.8
                          : 0,
                      color: ink,
                    ),
          ),
        ),
        const SizedBox(height: AppTheme.gapMd + 2),
        Reveal(
          index: 1,
          child: Text(
            tr(
              'Describe the problem and plumbers, electricians and cleaners '
              'near you reply with what they would charge. You pick one, and '
              'they are paid once you say the job is done.',
            ),
            style: context.text.bodyLarge!.copyWith(
              color: ink?.withValues(alpha: 0.86) ?? context.palette.muted,
              fontSize: wide ? 18 : null,
            ),
          ),
        ),
        const SizedBox(height: AppTheme.gapXl),
        Reveal(
          index: 2,
          child: _HeroSearch(catalog: catalog, onBrand: wide),
        ),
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
    (
      'Say what is wrong.',
      'Pick a service, add a photo if it helps, and choose when someone can '
          'come round.',
    ),
    (
      'Look at the prices.',
      'Providers nearby reply with what they would charge, and whether parts '
          'are included.',
    ),
    (
      'Accept one.',
      'You pay when you accept, and we keep the money while the work is done.',
    ),
    (
      'Say it is fixed.',
      'The provider is paid as soon as you confirm. Then you can leave a '
          'review.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final wide = context.isWide;
    return Container(
      margin: EdgeInsets.only(top: wide ? 72 : AppTheme.gapXxl + 8),
      padding: EdgeInsets.symmetric(vertical: wide ? 56 : AppTheme.gapXxl),
      color: context.colors.surface,
      child: PageWidth(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(tr('How a job works'), style: context.text.headlineMedium),
            const SizedBox(height: AppTheme.gapXl),
            LayoutBuilder(
              builder: (context, box) {
                // Two columns on computers, read across then down.
                final columns = wide ? 2 : 1;
                const gap = 48.0;
                final width = (box.maxWidth - gap * (columns - 1)) / columns;
                return Wrap(
                  spacing: gap,
                  runSpacing: AppTheme.gapXl,
                  children: [
                    for (final (i, (title, body)) in _steps.indexed)
                      SizedBox(
                        width: width,
                        child: _Step(
                          number: i + 1,
                          title: tr(title),
                          body: tr(body),
                        ),
                      ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// One step, as a numbered paragraph with its first words in bold.
class _Step extends StatelessWidget {
  const _Step({required this.number, required this.title, required this.body});

  final int number;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final style = context.text.bodyLarge!;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 28,
          child: Text(
            '$number',
            style: style.copyWith(
              color: context.colors.secondary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        Expanded(
          child: Text.rich(
            TextSpan(
              style: style.copyWith(color: context.palette.muted),
              children: [
                TextSpan(
                  text: '$title ',
                  style: TextStyle(
                    color: context.colors.onSurface,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                TextSpan(text: body),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// A photo beside where the money goes.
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
        Text(
          tr('We hold your payment until the job is done'),
          style: context.text.headlineMedium,
        ),
        const SizedBox(height: AppTheme.gapSm),
        Text(
          tr(
            'When you accept a bid, the money comes to us first. We pass it on '
            'to the provider once you confirm the work is finished.',
          ),
          style: context.text.bodyLarge!.copyWith(color: context.palette.muted),
        ),
        const SizedBox(height: AppTheme.gapXl),
        const _MoneyFlow(),
        const SizedBox(height: AppTheme.gapXl),
        TextButton.icon(
          style: TextButton.styleFrom(
            padding: EdgeInsets.zero,
            minimumSize: const Size(0, 40),
          ),
          onPressed: () => context.push('/guarantee'),
          iconAlignment: IconAlignment.end,
          icon: const Icon(Icons.arrow_forward_rounded, size: 18),
          label: Text(tr('What the 30-day guarantee covers')),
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

/// The three places the money is, as stops along one line.
class _MoneyFlow extends StatelessWidget {
  const _MoneyFlow();

  @override
  Widget build(BuildContext context) {
    final stops = [
      tr('You accept a bid and pay'),
      tr('Subidha 360 holds it'),
      tr('You confirm, the provider is paid'),
    ];
    final accent = context.colors.secondary;
    return Semantics(
      label: tr('You pay, the money is held safely, then the provider is paid'),
      child: ExcludeSemantics(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (i, stop) in stops.indexed)
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: accent,
                            shape: BoxShape.circle,
                          ),
                        ),
                        if (i < stops.length - 1)
                          Expanded(child: Container(height: 2, color: accent))
                        else
                          const Spacer(),
                      ],
                    ),
                    const SizedBox(height: AppTheme.gapSm),
                    Padding(
                      padding: const EdgeInsets.only(right: AppTheme.gapMd),
                      child: Text(stop, style: context.text.labelLarge),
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
      title: tr('Working in the Kathmandu Valley and Pokhara'),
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
                        tr('Do you fix things for a living?'),
                        style: context.text.headlineLarge,
                      ),
                      const SizedBox(height: AppTheme.gapSm),
                      Text(
                        tr(
                          'Pick jobs near you and quote your own price. '
                          'Joining is free, and you keep 90% of what each job '
                          'pays.',
                        ),
                        style: context.text.bodyLarge!.copyWith(
                          color: context.palette.muted,
                        ),
                      ),
                      const SizedBox(height: AppTheme.gapLg + 4),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(220, 52),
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
    // The answers are short, so they are shown open rather than folded away.
    return _Section(
      title: tr('Questions people ask us'),
      child: LayoutBuilder(
        builder: (context, box) {
          final columns = context.isWide ? 3 : 1;
          const gap = 40.0;
          final width = (box.maxWidth - gap * (columns - 1)) / columns;
          return Wrap(
            spacing: gap,
            runSpacing: AppTheme.gapXl,
            children: [
              for (final (question, answer) in items)
                SizedBox(
                  width: width,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(question, style: context.text.titleMedium),
                      const SizedBox(height: AppTheme.gapXs + 2),
                      Text(
                        answer,
                        style: context.text.bodyMedium!.copyWith(
                          color: context.palette.muted,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          );
        },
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
                tr('Post your job. It is free.'),
                textAlign: TextAlign.center,
                style: context.text.headlineLarge,
              ),
              const SizedBox(height: AppTheme.gapSm),
              Text(
                tr('You only pay when you accept a price you are happy with.'),
                textAlign: TextAlign.center,
                style: context.text.bodyLarge!.copyWith(
                  color: context.palette.muted,
                ),
              ),
              const SizedBox(height: AppTheme.gapLg + 4),
              FilledButton(
                style: FilledButton.styleFrom(minimumSize: const Size(200, 52)),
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
