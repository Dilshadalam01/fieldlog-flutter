import 'package:fieldlog/features/visits/data/models/visit_mapper.dart';
import 'package:fieldlog/features/visits/domain/entities/visit.dart';
import 'package:fieldlog/features/visits/domain/enums/sync_status.dart';
import 'package:fieldlog/features/visits/domain/enums/visit_outcome.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('VisitMapper', () {
    final instant = DateTime.parse('2026-04-01T00:01:02.123456+05:30');
    final visit = Visit(
      id: 'shop',
      shopName: 'Shop',
      outcome: VisitOutcome.orderPlaced,
      createdAt: instant,
    );

    test('all outcomes and statuses round trip with microsecond precision', () {
      for (final outcome in VisitOutcome.values) {
        for (final status in SyncStatus.values) {
          final failed = status == SyncStatus.failed;
          final record = visit.copyWith(
            outcome: outcome,
            syncStatus: status,
            note: 'Paid',
            retryCount: 1,
            lastAttemptAt: instant,
            syncedAt: status == SyncStatus.synced ? instant : null,
            nextRetryAt: failed
                ? instant.add(const Duration(seconds: 5))
                : null,
            lastSyncError: failed ? 'Offline' : null,
          );
          final map = VisitMapper.encode(record);
          expect(map['outcome'], outcome.name);
          expect(map['syncStatus'], status.name);
          expect(map['createdAt'], instant.microsecondsSinceEpoch);
          final decoded = VisitMapper.decode(record.id, map);
          expect(decoded, record);
          expect(decoded.createdAt.isUtc, isTrue);
          expect(decoded.lastAttemptAt?.isUtc, isTrue);
        }
      }
    });
    test('missing optional fields use pending defaults', () {
      final map = {
        'id': 'shop',
        'shopName': 'Shop',
        'outcome': 'orderPlaced',
        'createdAt': instant.microsecondsSinceEpoch,
      };
      expect(VisitMapper.decode('shop', map), visit);
      expect(VisitMapper.decode('shop', map).photoPath, isNull);
    });
    test(
      'relative photo references round trip and can be explicitly cleared',
      () {
        final withPhoto = visit.copyWith(photoPath: 'visit_photos/shop.jpg');
        final map = VisitMapper.encode(withPhoto);
        expect(map['photoPath'], 'visit_photos/shop.jpg');
        expect(VisitMapper.decode(visit.id, map), withPhoto);
        expect(withPhoto.copyWith(clearPhoto: true), visit);
      },
    );
    test('rejects corrupt identity, name, timestamp, enum and retry count', () {
      for (final invalid in <String, Object?>{
        'id': 'other',
        'shopName': '  ',
        'createdAt': null,
        'outcome': 'bad',
        'syncStatus': 'bad',
        'retryCount': -1,
      }.entries) {
        final map = VisitMapper.encode(visit)..[invalid.key] = invalid.value;
        expect(
          () => VisitMapper.decode(visit.id, map),
          throwsA(
            anyOf(
              isA<FormatException>(),
              isA<TypeError>(),
              isA<ArgumentError>(),
            ),
          ),
          reason: invalid.key,
        );
      }
    });
  });
}
