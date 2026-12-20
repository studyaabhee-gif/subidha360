import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../core/extensions/layout_extensions.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ui.dart';
import '../../jobs/domain/categories.dart';
import '../../jobs/presentation/job_map.dart';
import 'admin_widgets.dart';

typedef DemandJson = Map<String, dynamic>;

int _int(Object? v) => (v as num?)?.toInt() ?? 0;

/// One square of about 2 km on the demand map.
class DemandCell {
  const DemandCell({
    required this.lat,
    required this.lng,
    required this.jobs,
    this.place = '',
    this.unmatched = 0,
    this.noProviders = 0,
    this.providers = 0,
    this.topCategoryId = 0,
  });

  factory DemandCell.fromJson(DemandJson j) => DemandCell(
    lat: (j['lat'] as num).toDouble(),
    lng: (j['lng'] as num).toDouble(),
    place: j['place'] as String? ?? '',
    jobs: _int(j['jobs']),
    unmatched: _int(j['unmatched']),
    noProviders: _int(j['no_providers']),
    providers: _int(j['providers']),
    topCategoryId: _int(j['top_category_id']),
  );

  final double lat;
  final double lng;

  /// The commonest address given there.
  final String place;
  final int jobs;

  /// Jobs that ended without anyone hired.
  final int unmatched;

  /// Jobs no provider even heard about.
  final int noProviders;

  /// Verified providers covering the middle of the square today.
  final int providers;
  final int topCategoryId;

  /// Whether people here went without help.
  bool get gap => noProviders > 0 || unmatched > 0;

  Tone get tone => noProviders > 0
      ? Tone.danger
      : unmatched > 0
      ? Tone.warning
      : Tone.success;

  String get name => place.isEmpty
      ? '${lat.toStringAsFixed(2)}, ${lng.toStringAsFixed(2)}'
      : place;

  /// "5 requests · 3 reached nobody · 1 not hired · no providers".
  String get summary => [
    jobs == 1 ? '1 request' : '$jobs requests',
    if (noProviders > 0) '$noProviders reached nobody',
    if (unmatched > 0) '$unmatched not hired',
    switch (providers) {
      0 => 'no providers cover it',
      1 => '1 provider covers it',
      final n => '$n providers cover it',
    },
  ].join(' · ');
}

class DemandMap {
  const DemandMap({
    required this.days,
    required this.jobs,
    required this.unmatched,
    required this.noProviders,
    required this.cells,
    this.categoryId = 0,
  });

  factory DemandMap.fromJson(DemandJson j) => DemandMap(
    days: _int(j['days']),
    categoryId: _int(j['category_id']),
    jobs: _int(j['jobs']),
    unmatched: _int(j['unmatched']),
    noProviders: _int(j['no_providers']),
    cells: [
      for (final c in (j['cells'] as List?) ?? const [])
        DemandCell.fromJson(c as DemandJson),
    ],
  );

  final int days;
  final int categoryId;
  final int jobs;
  final int unmatched;
  final int noProviders;
  final List<DemandCell> cells;
}

typedef DemandQuery = ({int days, int categoryId});

final adminDemandProvider = FutureProvider.autoDispose
    .family<DemandMap, DemandQuery>((ref, q) async {
      final response = await ref
          .watch(dioProvider)
          .get<DemandJson>(
            '/v1/admin/demand',
            queryParameters: {
              'days': q.days,
              if (q.categoryId != 0) 'category': q.categoryId,
            },
          );
      return DemandMap.fromJson(response.data!);
    });

/// Where people asked for help and nobody could take it: where to recruit
/// providers next.
class AdminDemandPage extends ConsumerWidget {
  const AdminDemandPage({this.days = 30, this.categoryId = 0, super.key});

  final int days;
  final int categoryId;

  void _go(BuildContext context, {int? days, int? categoryId}) => context.go(
    Uri(
      path: '/admin/demand',
      queryParameters: {
        'days': '${days ?? this.days}',
        if ((categoryId ?? this.categoryId) != 0)
          'category': '${categoryId ?? this.categoryId}',
      },
    ).toString(),
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final query = (days: days, categoryId: categoryId);
    final value = ref.watch(adminDemandProvider(query));
    return AdminScaffold(
      section: AdminSection.demand,
      title: 'Demand map',
      body: AdminAsync(
        value: value,
        onRetry: () => ref.invalidate(adminDemandProvider(query)),
        builder: (d) {
          final gaps = d.cells.where((c) => c.gap).toList();
          return AdminPage(
            onRefresh: () => ref.refresh(adminDemandProvider(query).future),
            children: [
              Wrap(
                spacing: AppTheme.gapSm,
                runSpacing: AppTheme.gapSm,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  for (final n in const [7, 30, 90])
                    ChoiceChip(
                      label: Text('Last $n days'),
                      selected: days == n,
                      onSelected: (_) => _go(context, days: n),
                    ),
                  DropdownButton<int>(
                    value: categoryId,
                    onChanged: (v) => _go(context, categoryId: v ?? 0),
                    items: [
                      const DropdownMenuItem(
                        value: 0,
                        child: Text('Every service'),
                      ),
                      for (final c in serviceCategories)
                        DropdownMenuItem(value: c.id, child: Text(c.name)),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: AppTheme.gapLg),
              TileGrid(
                children: [
                  StatTile(
                    icon: Icons.post_add_rounded,
                    label: 'Requests',
                    value: '${d.jobs}',
                  ),
                  StatTile(
                    icon: Icons.person_search_rounded,
                    tone: Tone.danger,
                    label: 'Reached no provider',
                    value: '${d.noProviders}',
                    note: 'Nobody covers the place',
                  ),
                  StatTile(
                    icon: Icons.hourglass_disabled_rounded,
                    tone: Tone.warning,
                    label: 'Nobody hired',
                    value: '${d.unmatched}',
                    note: 'Ran out of time without a provider',
                  ),
                ],
              ),
              const SizedBox(height: AppTheme.gapLg),
              Panel(
                padding: EdgeInsets.zero,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                  child: SizedBox(
                    height: context.isWide ? 480 : 360,
                    child: _Map(cells: d.cells),
                  ),
                ),
              ),
              const SizedBox(height: AppTheme.gapSm),
              const _Legend(),
              const SizedBox(height: AppTheme.gapLg),
              SectionTitle(
                gaps.isEmpty ? 'No gaps' : 'Where people went without help',
              ),
              if (gaps.isEmpty)
                Text(
                  'Every request in this period reached a provider who '
                  'took it on.',
                  style: context.text.bodyMedium!.copyWith(
                    color: context.palette.muted,
                  ),
                )
              else
                Panel(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      for (var i = 0; i < gaps.length; i++) ...[
                        if (i > 0) const Divider(height: 1),
                        _GapRow(cell: gaps[i], showService: categoryId == 0),
                      ],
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

/// Kathmandu, where the map opens when there is nothing to show.
const _kathmandu = LatLng(27.7172, 85.3240);

class _Map extends StatelessWidget {
  const _Map({required this.cells});

  final List<DemandCell> cells;

  @override
  Widget build(BuildContext context) {
    final points = [for (final c in cells) LatLng(c.lat, c.lng)];
    final most = cells.fold(1, (m, c) => math.max(m, c.jobs));
    return FlutterMap(
      options: MapOptions(
        initialCenter: _kathmandu,
        initialZoom: 12,
        minZoom: 6,
        initialCameraFit: points.length < 2
            ? null
            : CameraFit.coordinates(
                coordinates: points,
                padding: const EdgeInsets.all(40),
                maxZoom: 14,
              ),
        interactionOptions: const InteractionOptions(
          flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
        ),
      ),
      children: [
        const MapTiles(),
        MarkerLayer(
          markers: [
            // Biggest first, so small squares sit on top and stay tappable.
            for (final c in [
              ...cells,
            ]..sort((a, b) => b.jobs.compareTo(a.jobs)))
              _marker(context, c, 18 + 30 * math.sqrt(c.jobs / most)),
          ],
        ),
        const MapCredit(),
      ],
    );
  }

  Marker _marker(BuildContext context, DemandCell c, double size) {
    final colors = context.palette.tone(c.tone);
    return Marker(
      point: LatLng(c.lat, c.lng),
      width: size,
      height: size,
      child: Tooltip(
        message: '${c.name}\n${c.summary}',
        child: Container(
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: colors.foreground.withValues(alpha: 0.75),
            border: Border.all(color: Colors.white, width: 1.5),
          ),
          child: Text(
            '${c.jobs}',
            style: context.text.labelSmall!.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) {
    Widget item(Tone tone, String label) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: context.palette.tone(tone).foreground,
          ),
        ),
        const SizedBox(width: AppTheme.gapXs),
        Flexible(child: Text(label, style: context.text.bodySmall)),
      ],
    );
    return Wrap(
      spacing: AppTheme.gapLg,
      runSpacing: AppTheme.gapXs,
      children: [
        item(Tone.danger, 'Some requests reached no provider'),
        item(Tone.warning, 'Some went unhired'),
        item(Tone.success, 'All reached providers'),
        Text(
          'Circles grow with the number of requests.',
          style: context.text.bodySmall!.copyWith(color: context.palette.muted),
        ),
      ],
    );
  }
}

class _GapRow extends StatelessWidget {
  const _GapRow({required this.cell, required this.showService});

  final DemandCell cell;
  final bool showService;

  @override
  Widget build(BuildContext context) {
    final colors = context.palette.tone(cell.tone);
    return ListTile(
      leading: CircleAvatar(
        backgroundColor: colors.background,
        child: Text(
          '${cell.jobs}',
          style: context.text.labelLarge!.copyWith(color: colors.foreground),
        ),
      ),
      title: Text(
        showService && cell.topCategoryId != 0
            ? '${cell.name} · mostly ${categoryOf(cell.topCategoryId).name}'
            : cell.name,
      ),
      subtitle: Text(cell.summary),
    );
  }
}
