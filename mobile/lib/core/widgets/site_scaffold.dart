import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../l10n/language.dart';
import '../../core/l10n/tr.dart';
import '../../features/auth/providers/auth_controller.dart';
import '../../features/jobs/domain/categories.dart';
import '../../features/legal/legal_pages.dart';
import '../extensions/context_extensions.dart';
import '../extensions/layout_extensions.dart';
import '../motion/effects.dart';
import '../theme/app_theme.dart';
import '../theme/theme_mode.dart';
import 'festival.dart';
import 'photo.dart';
import 'ui.dart';

const maxPageWidth = 1160.0;

/// Centres content at a comfortable reading width with page margins.
class PageWidth extends StatelessWidget {
  const PageWidth({
    required this.child,
    this.maxWidth = maxPageWidth,
    super.key,
  });

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final gutter = context.isWide ? AppTheme.gapXl : AppTheme.gapLg;
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth + gutter * 2),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: gutter),
          // Fills the column, so content starts at the page margin.
          child: SizedBox(width: double.infinity, child: child),
        ),
      ),
    );
  }
}

/// The top of an inner page: its title and controls on the page colour, with
/// a framed photo beside them on computers and below them on phones. The
/// photo illustrates the page; it is never a backdrop for the words.
class PageHeader extends StatelessWidget {
  const PageHeader({
    required this.photo,
    required this.child,
    this.points = const [],
    this.alignment = Alignment.center,
    this.maxWidth = maxPageWidth,
    super.key,
  });

  final String photo;
  final Widget child;

  /// Short facts shown as ticked chips under [child].
  final List<String> points;
  final Alignment alignment;
  final double maxWidth;

  /// The page title: larger on computers, where there is room for it.
  static TextStyle titleStyle(BuildContext context) => context.isWide
      ? context.text.displaySmall!.copyWith(fontSize: 40)
      : context.text.headlineLarge!;

  @override
  Widget build(BuildContext context) {
    final wide = context.isWide;
    final copy = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        child,
        if (points.isNotEmpty) ...[
          const SizedBox(height: AppTheme.gapLg),
          Wrap(
            spacing: AppTheme.gapSm,
            runSpacing: AppTheme.gapSm,
            children: [for (final point in points) _PointChip(point)],
          ),
        ],
      ],
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: context.palette.line)),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: wide ? 40 : AppTheme.gapXl),
        child: PageWidth(
          maxWidth: maxWidth,
          child: wide
              ? Row(
                  children: [
                    Expanded(flex: 6, child: copy),
                    const SizedBox(width: 48),
                    Expanded(
                      flex: 5,
                      child: _FramedPhoto(photo, alignment, large: true),
                    ),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    copy,
                    const SizedBox(height: AppTheme.gapLg),
                    _FramedPhoto(photo, alignment, large: false),
                  ],
                ),
        ),
      ),
    );
  }
}

/// A ticked, outlined chip for one short fact.
class _PointChip extends StatelessWidget {
  const _PointChip(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: context.colors.surface,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: context.palette.line),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.check_rounded, size: 15, color: context.colors.primary),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: context.text.labelMedium,
            ),
          ),
        ],
      ),
    );
  }
}

/// A photo with two generous opposite corners, set on a few quiet shapes
/// that peek out from behind it: a warm block, a tinted block and an outline.
class _FramedPhoto extends StatelessWidget {
  const _FramedPhoto(this.photo, this.alignment, {required this.large});

  final String photo;
  final Alignment alignment;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final big = Radius.circular(large ? 64 : 40);
    const small = Radius.circular(AppTheme.radiusLg + 4);
    final warm = context.palette.tone(Tone.warning).background;
    final tint = context.palette.tone(Tone.brand).background;
    final edge = large ? 20.0 : 12.0;
    return ExcludeSemantics(
      child: Stack(
        children: [
          Positioned.fill(
            child: Align(
              alignment: Alignment.topRight,
              child: FractionallySizedBox(
                widthFactor: 0.4,
                heightFactor: 0.62,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: warm,
                    borderRadius: BorderRadius.only(
                      topLeft: big,
                      topRight: small,
                      bottomRight: big,
                      bottomLeft: small,
                    ),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: 0,
            bottom: 0,
            width: large ? 120 : 72,
            height: large ? 92 : 56,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: tint,
                borderRadius: const BorderRadius.all(small),
              ),
            ),
          ),
          Positioned(
            right: 0,
            bottom: 0,
            width: large ? 104 : 64,
            height: large ? 96 : 58,
            child: DecoratedBox(
              decoration: BoxDecoration(
                border: Border.all(color: warm, width: 1.5),
                borderRadius: const BorderRadius.all(small),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(edge, edge, edge * 1.9, edge),
            child: ClipRRect(
              borderRadius: BorderRadius.only(
                topLeft: big,
                topRight: small,
                bottomRight: big,
                bottomLeft: small,
              ),
              child: AspectRatio(
                aspectRatio: large ? 16 / 9 : 2,
                // A very slow zoom keeps the photo alive.
                child: KenBurns(
                  zoom: 0.06,
                  child: AppPhoto(
                    photo,
                    alignment: alignment,
                    cacheWidth: 1200,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The public website frame: header, scrolling page and footer.
class SiteScaffold extends StatelessWidget {
  const SiteScaffold({
    required this.children,
    this.flushFooter = false,
    this.heroUnderHeader = false,
    super.key,
  });

  final List<Widget> children;

  /// Set when the page ends in a full-width photo that meets the footer.
  final bool flushFooter;

  /// Set when the first child is the page's hero, so the festival greeting
  /// goes below it rather than above.
  final bool heroUnderHeader;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const _SiteHeader(),
      endDrawer: context.isWide ? null : const _SiteDrawer(),
      body: Builder(
        builder: (context) => ListView(
          padding: EdgeInsets.zero,
          children: [
            if (heroUnderHeader) ...[
              children.first,
              const FestivalStrip(),
              ...children.skip(1),
            ] else ...[
              const FestivalStrip(),
              ...children,
            ],
            _SiteFooter(flush: flushFooter),
          ],
        ),
      ),
    );
  }
}

/// A flat bar with a hairline under it: page links on the left, the mark in
/// the middle and account actions on the right. It follows the theme, white
/// with the light logo by day and dark with the dark logo by night, as the
/// brand guide asks.
class _SiteHeader extends ConsumerWidget implements PreferredSizeWidget {
  const _SiteHeader();

  static const _barHeight = 60.0;

  @override
  Size get preferredSize => const Size.fromHeight(_barHeight + 1);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final signedIn = ref.watch(authControllerProvider).value != null;
    // Each page builds its own header, so reading the location once is enough.
    final path =
        GoRouter.maybeOf(context)?.routeInformationProvider.value.uri.path ??
        '';
    final wide = context.isWide;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.colors.surface,
        border: Border(bottom: BorderSide(color: context.palette.line)),
      ),
      child: SafeArea(
        bottom: false,
        child: PageWidth(
          child: Builder(
            builder: (context) {
              final logo = Semantics(
                button: true,
                label: tr('Subidha360 home'),
                child: InkWell(
                  borderRadius: BorderRadius.circular(AppTheme.radiusSm),
                  onTap: () => context.go('/'),
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 6),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        BrandMark(size: 32),
                        SizedBox(width: AppTheme.gapSm),
                        Wordmark(),
                      ],
                    ),
                  ),
                ),
              );
              final account = signedIn ? tr('My account') : tr('Log in');
              void openAccount() => context.go(signedIn ? '/home' : '/login');

              return SizedBox(
                height: _barHeight,
                child: wide
                    ? Row(
                        children: [
                          Expanded(
                            child: _Fit(
                              alignment: Alignment.centerLeft,
                              children: [
                                for (final (label, to) in [
                                  (tr('Services'), '/services'),
                                  (tr('Our guarantee'), '/guarantee'),
                                  (tr('Become a provider'), '/become-provider'),
                                ])
                                  _HeaderLink(
                                    label,
                                    active: path.startsWith(to),
                                    onTap: () => context.go(to),
                                  ),
                              ],
                            ),
                          ),
                          logo,
                          Expanded(
                            child: _Fit(
                              alignment: Alignment.centerRight,
                              children: [
                                const ThemeSwitch(compact: true),
                                const LanguageSwitch(),
                                const SizedBox(width: AppTheme.gapSm),
                                FilledButton.icon(
                                  style: FilledButton.styleFrom(
                                    minimumSize: const Size(0, 40),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: AppTheme.gapLg,
                                    ),
                                  ),
                                  onPressed: openAccount,
                                  icon: const Icon(
                                    Icons.person_rounded,
                                    size: 18,
                                  ),
                                  label: Text(account),
                                ),
                              ],
                            ),
                          ),
                        ],
                      )
                    : Row(
                        children: [
                          // Shrinks rather than overflowing on small phones
                          // with large text.
                          Expanded(
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: logo,
                              ),
                            ),
                          ),
                          const ThemeSwitch(compact: true),
                          const LanguageSwitch(compact: true),
                          TextButton(
                            style: TextButton.styleFrom(
                              minimumSize: const Size(48, 40),
                            ),
                            onPressed: openAccount,
                            child: Text(
                              signedIn ? tr('Account') : tr('Log in'),
                            ),
                          ),
                          IconButton(
                            tooltip: tr('Menu'),
                            icon: const Icon(Icons.menu_rounded),
                            onPressed: () =>
                                Scaffold.of(context).openEndDrawer(),
                          ),
                        ],
                      ),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// A row that shrinks to fit its half of the bar rather than overflowing,
/// which matters for the longer Nepali labels.
class _Fit extends StatelessWidget {
  const _Fit({required this.alignment, required this.children});

  final Alignment alignment;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: alignment,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: alignment,
        child: Row(mainAxisSize: MainAxisSize.min, children: children),
      ),
    );
  }
}

class _HeaderLink extends StatefulWidget {
  const _HeaderLink(this.label, {required this.active, required this.onTap});

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  State<_HeaderLink> createState() => _HeaderLinkState();
}

/// The page you are on is underlined in the accent; under a mouse the others
/// get a fainter line.
class _HeaderLinkState extends State<_HeaderLink> {
  var _hover = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final on = widget.active || _hover;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: Semantics(
          button: true,
          selected: widget.active,
          child: GestureDetector(
            onTap: widget.onTap,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOut,
              margin: const EdgeInsets.symmetric(horizontal: 12),
              padding: const EdgeInsets.symmetric(vertical: 6),
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(
                    width: 2,
                    color: widget.active
                        ? colors.primary
                        : _hover
                        ? context.palette.line
                        : Colors.transparent,
                  ),
                ),
              ),
              child: Text(
                widget.label,
                style: context.text.titleSmall!.copyWith(
                  color: on ? colors.onSurface : context.palette.muted,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SiteDrawer extends StatelessWidget {
  const _SiteDrawer();

  @override
  Widget build(BuildContext context) {
    Widget link(String label, IconData icon, String path) => ListTile(
      leading: Icon(icon),
      title: Text(label, style: context.text.titleSmall),
      onTap: () {
        Navigator.pop(context);
        context.go(path);
      },
    );
    return Drawer(
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(vertical: AppTheme.gapLg),
          children: [
            link(tr('Home'), Icons.home_outlined, '/'),
            link(tr('Services'), Icons.grid_view_rounded, '/services'),
            link(
              tr('Our guarantee'),
              Icons.verified_user_outlined,
              '/guarantee',
            ),
            link(
              tr('Become a provider'),
              Icons.handyman_outlined,
              '/become-provider',
            ),
          ],
        ),
      ),
    );
  }
}

class _SiteFooter extends StatelessWidget {
  const _SiteFooter({required this.flush});

  /// True when the page ends in a full-width photo, so no gap above.
  final bool flush;

  @override
  Widget build(BuildContext context) {
    final muted = context.text.bodySmall!.copyWith(
      color: context.palette.muted,
    );
    Widget heading(String text) => Padding(
      padding: const EdgeInsets.only(bottom: AppTheme.gapSm),
      child: Text(text, style: context.text.titleSmall),
    );
    Widget link(String label, String path) => InkWell(
      onTap: () => context.go(path),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Text(label, style: muted),
      ),
    );

    return Padding(
      padding: EdgeInsets.only(top: flush ? 0 : AppTheme.gapXxl + 16),
      child: Column(
        children: [
          Container(
            decoration: BoxDecoration(
              color: context.colors.surface,
              border: Border(top: BorderSide(color: context.palette.line)),
            ),
            padding: const EdgeInsets.symmetric(vertical: AppTheme.gapXxl + 8),
            child: PageWidth(
              child: Wrap(
                // Full width, so the columns start at the page margin.
                alignment: WrapAlignment.spaceBetween,
                spacing: 56,
                runSpacing: AppTheme.gapXl,
                children: [
                  SizedBox(
                    width: 300,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Wordmark(),
                        const SizedBox(height: AppTheme.gapSm),
                        Text(
                          tr(
                            'Home services in Nepal, with fair competing prices and '
                            'payment held safely until the work is done.',
                          ),
                          style: muted,
                        ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      heading(tr('Services')),
                      for (final category in serviceCategories.take(5))
                        link(category.name, '/services/${category.slug}'),
                    ],
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      heading(tr('Subidha360')),
                      link(tr('All services'), '/services'),
                      link(tr('Our guarantee'), '/guarantee'),
                      link(tr('Become a provider'), '/become-provider'),
                      link(tr('Photo credits'), '/photo-credits'),
                    ],
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      heading(tr('Legal')),
                      link(tr('Terms of use'), '/terms'),
                      link(tr('Privacy policy'), '/privacy'),
                      link(tr('Refunds and cancellations'), '/refunds'),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const _CompanyLine(),
        ],
      ),
    );
  }
}

/// The registered company details Nepal requires businesses to show. Hidden
/// until an admin enters them.
class _CompanyLine extends ConsumerWidget {
  const _CompanyLine();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final company = ref.watch(companyProvider).value;
    if (company == null || !company.isSet) return const SizedBox.shrink();
    return Container(
      width: double.infinity,
      color: context.colors.surface,
      padding: const EdgeInsets.only(bottom: AppTheme.gapXl),
      child: PageWidth(
        child: Text(
          '© ${DateTime.now().year} ${companyLine(company)}',
          style: context.text.bodySmall!.copyWith(color: context.palette.muted),
        ),
      ),
    );
  }
}
