import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/tr.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/motion/motion.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/extensions/layout_extensions.dart';
import '../../../core/widgets/photo.dart';
import '../../../core/widgets/service_icons.dart';
import '../../../core/widgets/site_scaffold.dart';
import '../../../core/widgets/ui.dart';
import '../../jobs/domain/categories.dart';
import '../data/catalog_repository.dart';
import '../domain/catalog.dart';
import 'catalog_widgets.dart';

/// Every service, narrowed by category or by a search in the person's own words.
class ServicesPage extends ConsumerStatefulWidget {
  const ServicesPage({this.slug, this.query, super.key});

  final String? slug;
  final String? query;

  @override
  ConsumerState<ServicesPage> createState() => _ServicesPageState();
}

class _ServicesPageState extends ConsumerState<ServicesPage> {
  late final _search = TextEditingController(text: widget.query ?? '');

  /// Marks the row of sidebar and results, which the sidebar stays inside.
  final _body = GlobalKey();

  /// One per category section, so the sidebar can scroll to a section and
  /// tell which one is on screen.
  final _sections = <int, GlobalKey>{};

  GlobalKey _sectionKey(int categoryId) =>
      _sections.putIfAbsent(categoryId, GlobalKey.new);

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  bool get _searching => _search.text.trim().isNotEmpty;

  /// Every category at once, each under its own heading. A chosen category
  /// or a search shows one plain list instead.
  bool get _grouped => widget.slug == null && !_searching;

  List<CatalogService> _visible(List<CatalogCategory> catalog) {
    final query = _search.text.trim();
    if (query.isNotEmpty) return catalog.search(query);
    final category = widget.slug == null
        ? null
        : catalog.categoryBySlug(widget.slug!);
    return category?.services ?? catalog.allServices;
  }

  void _scrollTo(BuildContext? target) {
    if (target == null) return;
    Scrollable.ensureVisible(
      target,
      duration: Motion.reduced(context) ? Duration.zero : Motion.slow,
      curve: Motion.curve,
    );
  }

  /// In the grouped view the sidebar moves down the page; elsewhere it opens
  /// the category's own page.
  void _choose(ServiceCategory? category) {
    if (!_grouped) {
      context.go(category == null ? '/services' : '/services/${category.slug}');
    } else if (category == null) {
      _scrollTo(_body.currentContext);
    } else {
      _scrollTo(_sections[category.id]?.currentContext);
    }
  }

  @override
  Widget build(BuildContext context) {
    final catalog = ref.watch(catalogProvider);
    final rows = catalog.value ?? const <CatalogCategory>[];
    final category = widget.slug == null
        ? null
        : rows.categoryBySlug(widget.slug!);
    final photo = category == null
        ? Photos.hero
        : categoryOf(category.id).banner;
    final wide = context.isWide;

    final results = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!wide) ...[
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                _CategoryChip(
                  label: tr('All'),
                  selected: widget.slug == null,
                  onTap: () => context.go('/services'),
                ),
                for (final item in serviceCategories)
                  _CategoryChip(
                    categoryId: item.id,
                    label: item.name,
                    selected: widget.slug == item.slug,
                    onTap: () => context.go('/services/${item.slug}'),
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppTheme.gapLg),
        ],
        ...switch (catalog) {
          AsyncData() => _results(rows),
          AsyncError(:final error) => [
            EmptyState(
              icon: Icons.cloud_off_rounded,
              title: tr("Couldn't load services"),
              message: ApiException.from(error).message,
              action: OutlinedButton(
                onPressed: () => ref.invalidate(catalogProvider),
                child: Text(tr('Try again')),
              ),
            ),
          ],
          _ => [const SkeletonCards()],
        },
      ],
    );

    return SiteScaffold(
      children: [
        PageHeader(
          photo: photo,
          alignment: const Alignment(0, 0.2),
          points: [
            tr('ID-checked providers'),
            tr('Pay only when it is done'),
            tr('30-day guarantee'),
          ],
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                category?.displayName ?? tr('All services'),
                style: PageHeader.titleStyle(context),
              ),
              const SizedBox(height: AppTheme.gapXs),
              Text(
                category?.displayTagline ??
                    tr('Search by your problem, or browse below.'),
                style: context.text.bodyLarge!.copyWith(
                  color: context.palette.muted,
                ),
              ),
              const SizedBox(height: AppTheme.gapLg),
              TextField(
                controller: _search,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: tr('Try "tap dripping" or "no hot water"'),
                  prefixIcon: Icon(Icons.search_rounded),
                ),
                onChanged: (_) => setState(() {}),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppTheme.gapXl),
        PageWidth(
          child: wide
              // The column on the left is given the whole height of the
              // list, so that it can still be clicked after sliding down
              // beside it. A short list is padded to the column's height.
              ? Stack(
                  key: _body,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(
                        left: _Rail.width + AppTheme.gapXxl,
                      ),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          minHeight: _Rail.height,
                        ),
                        child: results,
                      ),
                    ),
                    Positioned(
                      left: 0,
                      top: 0,
                      bottom: 0,
                      width: _Rail.width,
                      child: _Rail(
                        boundary: _body,
                        search: _search,
                        onSearch: () => setState(() {}),
                        slug: widget.slug,
                        // Only the grouped view has sections to follow.
                        sections: _grouped ? _sections : const {},
                        onChoose: _choose,
                      ),
                    ),
                  ],
                )
              : KeyedSubtree(key: _body, child: results),
        ),
      ],
    );
  }

  List<Widget> _results(List<CatalogCategory> catalog) {
    final services = _visible(catalog);
    if (services.isEmpty) {
      return [
        EmptyState(
          icon: Icons.search_off_rounded,
          title: tr('No exact match'),
          message: tr(
            'Post it anyway. Describe the problem and providers will bid.',
          ),
          action: FilledButton(
            onPressed: () => context.push('/jobs/new'),
            child: Text(tr('Describe your job')),
          ),
        ),
      ];
    }
    return [
      if (_grouped)
        for (final category in catalog)
          if (category.services.isNotEmpty)
            _CategorySection(key: _sectionKey(category.id), category: category)
          else
            const SizedBox.shrink()
      else
        ServiceRows(services: services),
      const _NotListed(),
    ];
  }
}

/// The categories in a column on the left of wide screens, with a search
/// box above them. It stays in view while the list beside it scrolls, and in
/// the grouped view it marks the category whose section is on screen.
class _Rail extends StatefulWidget {
  const _Rail({
    required this.boundary,
    required this.search,
    required this.onSearch,
    required this.slug,
    required this.sections,
    required this.onChoose,
  });

  /// The row this column sits in. It never slides past the row's foot.
  final GlobalKey boundary;
  final TextEditingController search;
  final VoidCallback onSearch;
  final String? slug;

  /// The section for each category ID; empty when there are no sections.
  final Map<int, GlobalKey> sections;
  final ValueChanged<ServiceCategory?> onChoose;

  static const width = 250.0;

  /// Room for the search box and every category.
  static const height = 640.0;

  @override
  State<_Rail> createState() => _RailState();
}

class _RailState extends State<_Rail> {
  static const _margin = AppTheme.gapLg;

  /// How far the column has slid down its row to stay in view.
  final _slide = ValueNotifier<double>(0);

  /// The category whose section is at the top of the screen, if any.
  final _current = ValueNotifier<int?>(null);

  /// The search box and list themselves, without the room they slide in.
  final _content = GlobalKey();

  ScrollPosition? _position;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final position = Scrollable.maybeOf(context)?.position;
    if (position == _position) return;
    _position?.removeListener(_follow);
    _position = position?..addListener(_follow);
  }

  @override
  void dispose() {
    _position?.removeListener(_follow);
    _slide.dispose();
    _current.dispose();
    super.dispose();
  }

  /// How far the page must scroll to bring [box] to the top of the screen.
  double? _reveal(RenderObject? box) {
    if (box == null || !box.attached) return null;
    return RenderAbstractViewport.maybeOf(box)
        ?.getOffsetToReveal(box, 0)
        .offset;
  }

  void _follow() {
    final position = _position;
    final self = _content.currentContext?.findRenderObject();
    final row = widget.boundary.currentContext?.findRenderObject();
    if (position == null || self is! RenderBox || row is! RenderBox) return;
    // Measured from the fixed outer box: the content itself has moved.
    final top = _reveal(context.findRenderObject());
    if (top == null) return;
    final room = row.size.height - self.size.height;
    _slide.value = (position.pixels + _margin - top).clamp(
      0.0,
      room > 0 ? room : 0.0,
    );

    // The last section whose heading has reached the upper part of the
    // screen is the one being read.
    //
    // The last sections sit too close to the end of the page for their
    // headings ever to get that high, so over the final screenful the
    // reading line slides down to the bottom edge. At the very end, the
    // last heading on screen is the one marked.
    const lead = 140.0;
    final screen = position.viewportDimension;
    final left = position.maxScrollExtent - position.pixels;
    final near = screen > lead ? (1 - left / screen).clamp(0.0, 1.0) : 0.0;
    // Squared, so the line only hurries down right at the end.
    final line = position.pixels + lead + (screen - lead) * near * near;
    int? current;
    for (final MapEntry(key: id, value: key) in widget.sections.entries) {
      final at = _reveal(key.currentContext?.findRenderObject());
      if (at != null && at <= line) current = id;
    }
    _current.value = current;
  }

  @override
  Widget build(BuildContext context) {
    // Sizes are only known after layout, so measure once this frame is laid
    // out; scrolling keeps it up to date after that.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _follow();
    });

    Widget item(String label, bool selected, Widget icon, VoidCallback onTap) =>
        Padding(
          padding: const EdgeInsets.only(bottom: 2),
          child: GlyphHover(
            child: ListTile(
              dense: true,
              selected: selected,
              selectedTileColor: context.colors.primaryContainer,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppTheme.radiusMd),
              ),
              leading: icon,
              title: Text(label, style: context.text.titleSmall),
              onTap: onTap,
            ),
          ),
        );

    final following = widget.sections.isNotEmpty;
    return SizedBox(
      width: _Rail.width,
      child: Align(
        alignment: Alignment.topCenter,
        child: ValueListenableBuilder(
          valueListenable: _slide,
          builder: (context, slide, child) =>
              Transform.translate(offset: Offset(0, slide), child: child),
          child: ValueListenableBuilder(
            key: _content,
            valueListenable: _current,
            builder: (context, current, _) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                // Search stays within reach however far down the list is.
                TextField(
                  controller: widget.search,
                  textInputAction: TextInputAction.search,
                  style: context.text.bodyMedium,
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: tr('Search services'),
                    prefixIcon: const Icon(Icons.search_rounded, size: 20),
                  ),
                  onChanged: (_) => widget.onSearch(),
                ),
                const SizedBox(height: AppTheme.gapMd),
                item(
                  tr('All services'),
                  following ? current == null : widget.slug == null,
                  const Icon(Icons.apps_rounded),
                  () => widget.onChoose(null),
                ),
                for (final c in serviceCategories)
                  item(
                    c.name,
                    following ? current == c.id : widget.slug == c.slug,
                    ServiceGlyph(categoryId: c.id, size: 30),
                    () => widget.onChoose(c),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// One category in the grouped view: its name and how many services it has,
/// then its services as rows. Wide screens show the category's photo once,
/// beside the rows, instead of once per service.
class _CategorySection extends StatelessWidget {
  const _CategorySection({required this.category, super.key});

  final CatalogCategory category;

  @override
  Widget build(BuildContext context) {
    final wide = context.isWide;
    final info = categoryOf(category.id);
    final count = category.services.length;
    final rows = ServiceRows(services: category.services);
    const photoWidth = 190.0;
    return Padding(
      padding: EdgeInsets.only(bottom: wide ? 48 : AppTheme.gapXxl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              ServiceGlyph(categoryId: category.id, size: 34),
              const SizedBox(width: AppTheme.gapMd),
              Flexible(
                child: Text(
                  category.displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.headlineSmall,
                ),
              ),
              const SizedBox(width: AppTheme.gapSm),
              Text(
                '· ${count == 1 ? tr('1 service') : tr('{0} services', ['$count'])}',
                style: context.text.bodyMedium!.copyWith(
                  color: context.palette.muted,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppTheme.gapLg),
          if (wide)
            // The rows set the height; the photo fills the space beside them.
            Stack(
              children: [
                Positioned(
                  left: 0,
                  top: 0,
                  bottom: 0,
                  width: photoWidth,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(AppTheme.radiusSm),
                    child: ExcludeSemantics(
                      child: AppPhoto(
                        info.photo,
                        alignment: info.focus,
                        cacheWidth: 500,
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(
                    left: photoWidth + AppTheme.gapXl,
                  ),
                  child: rows,
                ),
              ],
            )
          else
            rows,
        ],
      ),
    );
  }
}

/// The foot of the list: somewhere to go for a problem that is not on it.
class _NotListed extends StatelessWidget {
  const _NotListed();

  @override
  Widget build(BuildContext context) {
    final wide = context.isWide;
    final words = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(tr("Can't find it?"), style: context.text.titleLarge),
        const SizedBox(height: AppTheme.gapXs),
        Text(
          tr('Describe the problem and providers will send bids.'),
          style: context.text.bodyMedium!.copyWith(
            color: context.palette.muted,
          ),
        ),
      ],
    );
    final button = FilledButton(
      style: FilledButton.styleFrom(minimumSize: const Size(160, 48)),
      onPressed: () => context.push('/jobs/new'),
      child: Text(tr('Post a job')),
    );
    return Container(
      margin: const EdgeInsets.only(top: AppTheme.gapLg),
      padding: EdgeInsets.all(wide ? AppTheme.gapXl : AppTheme.gapLg),
      decoration: BoxDecoration(
        color: context.colors.surface,
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        border: Border.all(color: context.palette.line),
      ),
      child: wide
          ? Row(
              children: [
                Expanded(child: words),
                const SizedBox(width: AppTheme.gapLg),
                button,
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                words,
                const SizedBox(height: AppTheme.gapLg),
                button,
              ],
            ),
    );
  }
}

class _CategoryChip extends StatelessWidget {
  const _CategoryChip({
    required this.label,
    this.categoryId,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int? categoryId;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: AppTheme.gapSm),
      child: ChoiceChip(
        avatar: categoryId == null
            ? null
            : ServiceGlyph(categoryId: categoryId!, size: 18, tile: false),
        label: Text(label),
        selected: selected,
        showCheckmark: false,
        selectedColor: context.colors.primaryContainer,
        backgroundColor: context.colors.surface,
        side: BorderSide(
          color: selected ? context.colors.primary : context.palette.line,
        ),
        onSelected: (_) => onTap(),
      ),
    );
  }
}
