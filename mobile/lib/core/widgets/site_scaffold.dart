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
import '../theme/app_theme.dart';
import '../theme/theme_mode.dart';
import 'festival.dart';
import 'nepal_graphics.dart';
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

  /// Set when the first child is a brand-sweep hero that runs up behind the
  /// header itself, leaving room for it with [headerInset]. Other pages get
  /// a band of the sweep behind the header.
  final bool heroUnderHeader;

  /// How far down the floating header reaches, status bar included. Read it
  /// inside the page, below the scaffold.
  static double headerInset(BuildContext context) =>
      MediaQuery.paddingOf(context).top;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const _SiteHeader(),
      // The page scrolls under the floating header.
      extendBodyBehindAppBar: true,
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
              Container(
                height: headerInset(context),
                decoration: BoxDecoration(gradient: context.palette.hero),
              ),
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

/// A floating white bar over the brand sweep: page links on the left, the
/// mark in the middle and account actions on the right. It stays white in
/// dark mode too, so it reads as one solid object over the gradient.
class _SiteHeader extends ConsumerWidget implements PreferredSizeWidget {
  const _SiteHeader();

  static const _barHeight = 60.0;
  static const _margin = 12.0;

  @override
  Size get preferredSize => const Size.fromHeight(_barHeight + _margin * 2);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final signedIn = ref.watch(authControllerProvider).value != null;
    // Each page builds its own header, so reading the location once is enough.
    final path =
        GoRouter.maybeOf(context)?.routeInformationProvider.value.uri.path ??
        '';
    final wide = context.isWide;
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: _margin),
        child: PageWidth(
          child: Theme(
            data: AppTheme.light(),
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

                return Container(
                  height: _barHeight,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF111220).withValues(alpha: 0.22),
                        blurRadius: 28,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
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
                                    (
                                      tr('Become a provider'),
                                      '/become-provider',
                                    ),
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
                                      shape: const StadiumBorder(),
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
                                shape: const StadiumBorder(),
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

/// The page you are on sits in a soft pill; under a mouse the others get a
/// fainter one.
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
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              decoration: BoxDecoration(
                color: widget.active
                    ? colors.primaryContainer
                    : _hover
                    ? colors.primaryContainer.withValues(alpha: 0.55)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                widget.label,
                style: context.text.titleSmall!.copyWith(
                  color: on ? colors.onPrimaryContainer : colors.onSurface,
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

  /// True when the page ends in a full-width photo, so no gap or skyline.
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
          if (!flush)
            HimalayaSkyline(
              color: context.colors.surface,
              farColor: context.palette.line,
              height: 90,
            ),
          Container(
            color: context.colors.surface,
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
