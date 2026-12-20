import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:subidha360/core/storage/install_id.dart';
import 'package:subidha360/features/admin/data/admin_ops_api.dart';
import 'package:subidha360/core/theme/app_theme.dart';
import 'package:subidha360/features/admin/domain/admin_models.dart';
import 'package:subidha360/features/admin/presentation/demand_page.dart';
import 'package:subidha360/features/admin/presentation/storage_panel.dart';

FlagRow _flag(String reason) => FlagRow.fromJson({
  'id': 'f',
  'reporter': {'id': 'system'},
  'reported': {'id': 'u'},
  'reason': reason,
  'status': 'OPEN',
  'created_at': '2026-12-18T00:00:00Z',
});

void main() {
  group('fraud alerts', () {
    test('the install ID is made once and kept', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final first = installId(prefs);
      expect(first, matches(RegExp(r'^[0-9a-f]{32}$')));
      expect(installId(prefs), first);
    });

    test('automatic fraud flags read plainly', () {
      expect(
        _flag('repeat_cancellations').reasonLabel,
        'Keeps cancelling after booking',
      );
      expect(_flag('many_disputes').reasonLabel, 'In many disputes');
      expect(
        _flag('shared_device').reasonLabel,
        'Same phone as other accounts',
      );
      expect(_flag('shared_device').automatic, isTrue);
    });

    test('accounts on the same phone are read from the person', () {
      final row = LinkedAccount.fromJson({
        'id': 'b',
        'name': 'Hari',
        'phone': '+9779800000001',
        'suspended': true,
        'last_seen': '2026-12-17T10:00:00Z',
      });
      expect(row.suspended, isTrue);
      expect(row.lastSeen, DateTime.utc(2026, 12, 17, 10));
    });
  });

  group('demand map', () {
    test('reads the API reply', () {
      final map = DemandMap.fromJson({
        'days': 30,
        'category_id': 0,
        'jobs': 4,
        'unmatched': 1,
        'no_providers': 2,
        'cells': [
          {
            'lat': 28.21,
            'lng': 83.99,
            'place': 'Lakeside',
            'jobs': 3,
            'unmatched': 1,
            'no_providers': 2,
            'providers': 0,
            'top_category_id': 7,
          },
        ],
      });
      expect(map.jobs, 4);
      expect(map.noProviders, 2);
      final cell = map.cells.single;
      expect(cell.name, 'Lakeside');
      expect(cell.topCategoryId, 7);
      expect(
        cell.summary,
        '3 requests · 2 reached nobody · 1 not hired · no providers cover it',
      );
    });

    test('an empty reply has no squares', () {
      expect(DemandMap.fromJson({'days': 7}).cells, isEmpty);
    });

    test('colour follows how badly people went without help', () {
      const nobody = DemandCell(lat: 1, lng: 2, jobs: 2, noProviders: 1);
      const unhired = DemandCell(lat: 1, lng: 2, jobs: 2, unmatched: 1);
      const fine = DemandCell(lat: 1, lng: 2, jobs: 1, providers: 1);
      expect(nobody.tone, Tone.danger);
      expect(unhired.tone, Tone.warning);
      expect(fine.tone, Tone.success);
      expect(fine.gap, isFalse);
      expect(fine.name, '1.00, 2.00');
      expect(fine.summary, '1 request · 1 provider covers it');
    });
  });

  group('storage', () {
    test('sizes read plainly', () {
      expect(formatBytes(512), '512 bytes');
      expect(formatBytes(1536), '1.50 KB');
      expect(formatBytes(96 << 20), '96.0 MB');
      expect(formatBytes(10 << 30), '10.0 GB');
    });

    test('warns as the database fills', () {
      StorageUsage at(double share, {String store = 'R2'}) => StorageUsage(
        databaseBytes: (share * (10 << 30)).round(),
        limitBytes: 10 << 30,
        store: store,
      );
      expect(at(0.2).tone, Tone.success);
      expect(at(0.2, store: '').tone, Tone.warning);
      expect(at(0.75).tone, Tone.warning);
      expect(at(0.95).tone, Tone.danger);
      final u = StorageUsage.fromJson({
        'database_bytes': 100,
        'limit_bytes': 1000,
        'store': '',
        'in_database': [
          {'kind': 'Job photos', 'files': 3, 'bytes': 30},
          {'kind': 'Job videos', 'files': 1, 'bytes': 50},
        ],
      });
      expect(u.used, 0.1);
      expect((u.filesWaiting, u.bytesWaiting), (4, 80));
    });
  });
}
