import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/theme/app_theme.dart';
import 'admin_widgets.dart';

int _int(Object? v) => (v as num?)?.toInt() ?? 0;

/// "640 KB", "3.2 MB", "1.25 GB".
String formatBytes(int bytes) {
  const units = ['bytes', 'KB', 'MB', 'GB', 'TB'];
  var v = bytes.toDouble();
  var i = 0;
  while (v >= 1024 && i < units.length - 1) {
    v /= 1024;
    i++;
  }
  if (i == 0) return '$bytes bytes';
  final digits = v >= 100 ? 0 : (v >= 10 ? 1 : 2);
  return '${v.toStringAsFixed(digits)} ${units[i]}';
}

/// One kind of file whose contents are still in the database.
class StoredKind {
  const StoredKind(this.kind, this.files, this.bytes);

  final String kind;
  final int files;
  final int bytes;
}

/// How full the database is, from GET /v1/admin/storage.
class StorageUsage {
  const StorageUsage({
    required this.databaseBytes,
    required this.limitBytes,
    this.store = '',
    this.inDatabase = const [],
  });

  factory StorageUsage.fromJson(Map<String, dynamic> j) => StorageUsage(
    databaseBytes: _int(j['database_bytes']),
    limitBytes: _int(j['limit_bytes']),
    store: j['store'] as String? ?? '',
    inDatabase: [
      for (final k in (j['in_database'] as List?) ?? const [])
        StoredKind(
          (k as Map<String, dynamic>)['kind'] as String? ?? '',
          _int(k['files']),
          _int(k['bytes']),
        ),
    ],
  );

  final int databaseBytes;
  final int limitBytes;

  /// Where new files go; empty means the database.
  final String store;
  final List<StoredKind> inDatabase;

  double get used => limitBytes <= 0 ? 0 : databaseBytes / limitBytes;

  Tone get tone => used >= 0.9
      ? Tone.danger
      : used >= 0.7 || store.isEmpty
      ? Tone.warning
      : Tone.success;

  int get filesWaiting => inDatabase.fold(0, (n, k) => n + k.files);
  int get bytesWaiting => inDatabase.fold(0, (n, k) => n + k.bytes);
}

final adminStorageProvider = FutureProvider.autoDispose<StorageUsage>((
  ref,
) async {
  final response = await ref
      .watch(dioProvider)
      .get<Map<String, dynamic>>('/v1/admin/storage');
  return StorageUsage.fromJson(response.data!);
});

/// Database size against its limit, and whether files are kept elsewhere.
class StoragePanel extends ConsumerWidget {
  const StoragePanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(adminStorageProvider);
    return value.when(
      loading: () => const SizedBox(
        height: 48,
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (_, _) => Text(
        'Could not measure the database.',
        style: context.text.bodyMedium!.copyWith(color: context.palette.muted),
      ),
      data: (u) {
        final colors = context.palette.tone(u.tone);
        return Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Database: ${formatBytes(u.databaseBytes)} of '
                '${formatBytes(u.limitBytes)}',
                style: context.text.titleMedium,
              ),
              const SizedBox(height: AppTheme.gapSm),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: u.used.clamp(0, 1),
                  minHeight: 8,
                  color: colors.foreground,
                  backgroundColor: colors.background,
                ),
              ),
              const SizedBox(height: AppTheme.gapSm),
              Text(
                u.store.isEmpty
                    ? 'Photos, ID documents, chat files and videos are kept '
                          'in the database. Set up a file store before it '
                          'fills up.'
                    : u.filesWaiting > 0
                    ? '${u.filesWaiting} files '
                          '(${formatBytes(u.bytesWaiting)}) are still moving '
                          'to the ${u.store}.'
                    : 'Files are kept in the ${u.store}.',
                style: context.text.bodyMedium!.copyWith(
                  color: context.palette.muted,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
