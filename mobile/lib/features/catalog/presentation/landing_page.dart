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
            gap: context.isWide ? AppTheme.gapLg : AppTheme.gapMd,
            children: [
              for (final category in serviceCategories)
                CategoryTile(
                  category: category,
                  description: catalog
                      .categoryBySlug(category.slug)
                      ?.displayTagline,
                ),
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
            child: _PopularRows(
              services: catalog.popularVariety.take(6).toList(),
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
    final copy = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      // Each line rises in just after the one before it.
      children: [
        const Reveal(child: _HeroEyebrow()),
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
              color: context.palette.muted,
              fontSize: wide ? 18 : null,
            ),
          ),
        ),
        const SizedBox(height: AppTheme.gapXl),
        Reveal(index: 3, child: _HeroSearch(catalog: catalog)),
        const SizedBox(height: AppTheme.gapXl),
        const Reveal(index: 4, child: _Promises()),
      ],
    );

    final photoAlt = tr(
      'A Subidha360 provider welcomed at a carved door in Lalitpur',
    );
    final frame = BoxDecoration(
      color: context.colors.surface,
      border: Border(bottom: BorderSide(color: context.palette.line)),
    );
    if (wide) {
      // On computers the photo has its own frame, so no card covers the
      // people in it, however wide the window is.
      return DecoratedBox(
        decoration: frame,
        child: Padding(
          padding: const EdgeInsets.only(top: 56, bottom: 64),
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
                          borderRadius: BorderRadius.circular(
                            AppTheme.radiusLg,
                          ),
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
      );
    }
    // On phones the photo is its own block above the words, so nothing
    // covers the people in it.
    return DecoratedBox(
      decoration: frame,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 220,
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
            padding: const EdgeInsets.symmetric(vertical: AppTheme.gapXl),
            child: PageWidth(child: copy),
          ),
        ],
      ),
    );
  }
}

/// Search that takes the person's own words, not a category name.
class _HeroSearch extends StatefulWidget {
  const _HeroSearch({required this.catalog});

  final List<CatalogCategory> catalog;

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
            final base = context.colors.onSurface;
            final soft = context.palette.muted;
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

/// The small line above the headline: a short rule and a label, in place of
/// a badge.
class _HeroEyebrow extends StatelessWidget {
  const _HeroEyebrow();

  @override
  Widget build(BuildContext context) {
    final colour = context.colors.primary;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 22, height: 2, color: colour),
        const SizedBox(width: AppTheme.gapSm + 2),
        Flexible(
          child: Text(
            appLanguage == AppLanguage.english
                ? tr('Built for homes in Nepal').toUpperCase()
                : tr('Built for homes in Nepal'),
            style: context.text.labelMedium!.copyWith(
              color: colour,
              fontWeight: FontWeight.w700,
              letterSpacing: appLanguage == AppLanguage.english ? 1.4 : 0,
            ),
          ),
        ),
      ],
    );
  }
}

/// Three things the service actually does, set as a quiet row of facts
/// rather than marketing badges.
class _Promises extends StatelessWidget {
  const _Promises();

  @override
  Widget build(BuildContext context) {
    final text = context.colors.onSurface;
    final icon = context.colors.primary;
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
      child: Glass(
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
      decoration: BoxDecoration(
        color: context.colors.surface,
        border: Border.symmetric(
          horizontal: BorderSide(color: context.palette.line),
        ),
      ),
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
            PosterTile(
              photo: photo,
              title: name,
              subtitle: landmark,
              action: tr('View services'),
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
                          minimumSize: const Size(220, 48),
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
      child: _FaqList(items: items),
    );
  }
}

/// Questions as plain rows between hairlines. One answer is open at a time:
/// opening another closes the last.
class _FaqList extends StatefulWidget {
  const _FaqList({required this.items});

  final List<(String, String)> items;

  @override
  State<_FaqList> createState() => _FaqListState();
}

class _FaqListState extends State<_FaqList> {
  int? _open;

  @override
  Widget build(BuildContext context) {
    final line = Divider(height: 1, color: context.palette.line);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        line,
        for (final (i, (question, answer)) in widget.items.indexed) ...[
          _FaqRow(
            question: question,
            answer: answer,
            open: _open == i,
            onTap: () => setState(() => _open = _open == i ? null : i),
          ),
          line,
        ],
      ],
    );
  }
}

class _FaqRow extends StatefulWidget {
  const _FaqRow({
    required this.question,
    required this.answer,
    required this.open,
    required this.onTap,
  });

  final String question;
  final String answer;
  final bool open;
  final VoidCallback onTap;

  @override
  State<_FaqRow> createState() => _FaqRowState();
}

class _FaqRowState extends State<_FaqRow> {
  var _hover = false;

  @override
  Widget build(BuildContext context) {
    final wide = context.isWide;
    final open = widget.open;
    final calm = Motion.reduced(context);

    final answer = Align(
      alignment: Alignment.centerLeft,
      child: ConstrainedBox(
        // A readable line length, however wide the page is.
        constraints: const BoxConstraints(maxWidth: 720),
        child: Padding(
          padding: const EdgeInsets.only(top: AppTheme.gapMd, right: 56),
          child: Text(
            widget.answer,
            style: context.text.bodyLarge!.copyWith(
              color: context.palette.muted,
            ),
          ),
        ),
      ),
    );
    final body = open ? answer : const SizedBox(width: double.infinity);

    return Semantics(
      button: true,
      expanded: open,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: wide ? 28 : AppTheme.gapLg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      // The question nudges right under a mouse.
                      child: AnimatedPadding(
                        duration: Motion.fast,
                        curve: Motion.curve,
                        padding: EdgeInsets.only(left: _hover && !calm ? 6 : 0),
                        child: Text(
                          widget.question,
                          style:
                              (wide
                                      ? context.text.headlineSmall
                                      : context.text.titleMedium)!
                                  .copyWith(fontWeight: FontWeight.w500),
                        ),
                      ),
                    ),
                    const SizedBox(width: AppTheme.gapLg),
                    // A filled disc with a plus; open, it empties to an
                    // outline and the plus turns into a minus.
                    AnimatedContainer(
                      duration: Motion.medium,
                      curve: Motion.curve,
                      width: wide ? 40 : 34,
                      height: wide ? 40 : 34,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        // The same teal as the buttons, in both themes.
                        color: open
                            ? context.colors.primary.withValues(alpha: 0)
                            : context.colors.primary,
                        border: Border.all(
                          color: context.colors.primary,
                          width: 1.5,
                        ),
                      ),
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          for (final upright in [false, true])
                            AnimatedRotation(
                              turns: upright && !open ? 0.25 : 0,
                              duration: Motion.medium,
                              curve: Motion.curve,
                              child: AnimatedContainer(
                                duration: Motion.medium,
                                width: 13,
                                height: 1.6,
                                color: open
                                    ? context.colors.primary
                                    : context.colors.onPrimary,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
                // The answer opens downwards and fades in. With reduced
                // motion it simply appears.
                if (calm)
                  body
                else
                  AnimatedSize(
                    duration: Motion.medium,
                    curve: Motion.curve,
                    alignment: Alignment.topCenter,
                    child: AnimatedSwitcher(
                      duration: Motion.medium,
                      child: KeyedSubtree(key: ValueKey(open), child: body),
                    ),
                  ),
              ],
            ),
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
                style: FilledButton.styleFrom(minimumSize: const Size(200, 48)),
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

/// The popular services as the same plain rows the services page uses, in
/// two columns where there is room.
class _PopularRows extends StatelessWidget {
  const _PopularRows({required this.services});

  final List<CatalogService> services;

  @override
  Widget build(BuildContext context) {
    if (!context.isWide || services.length < 2) {
      return ServiceRows(services: services, glyphs: true);
    }
    // An even number, so the two columns end level.
    final even = services.sublist(0, services.length & ~1);
    final half = even.length ~/ 2;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: ServiceRows(services: even.sublist(0, half), glyphs: true),
        ),
        const SizedBox(width: AppTheme.gapXxl),
        Expanded(
          child: ServiceRows(services: even.sublist(half), glyphs: true),
        ),
      ],
    );
  }
}
