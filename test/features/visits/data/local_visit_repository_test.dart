import 'dart:async';
import 'dart:io';

import 'package:fieldlog/features/visits/data/datasources/visit_local_source.dart';
import 'package:fieldlog/features/visits/data/repositories/local_visit_repository.dart';
import 'package:fieldlog/features/visits/domain/entities/visit.dart';
import 'package:fieldlog/features/visits/domain/enums/sync_status.dart';
import 'package:fieldlog/features/visits/domain/enums/visit_outcome.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';

void main() {
  late Box<dynamic> box;
  late LocalVisitRepository repository;
  final visit = Visit(
    id: 'test',
    shopName: 'Market',
    outcome: VisitOutcome.noOrder,
    note: "Regular customer",
    createdAt: DateTime.utc(2026, 1, 4, 5, 6, 7, 8, 9),
  );
  Future<void> open() async {
    box = await Hive.openBox<dynamic>('visits', crashRecovery: false);
    repository = LocalVisitRepository(VisitLocalSource(box));
  }

  setUp(() async {
    final directory = await Directory.systemTemp.createTemp('fieldlog_visits_');
    Hive.init(directory.path);
    addTearDown(() async {
      await Hive.close();
      await directory.delete(recursive: true);
    });
    await open();
  });

  test(
    'initial snapshot and immediate changes survive closing and reopening Hive',
    () async {
      final events = StreamIterator(repository.watchVisits());
      addTearDown(events.cancel);
      expect(await events.moveNext(), true);
      expect(events.current, isEmpty);
      await repository.save(visit);
      expect(await events.moveNext(), true);
      expect(events.current, [visit]);
      expect(box.keys, [visit.id]);
      await expectLater(repository.save(visit), throwsStateError);
      final failed = visit.copyWith(
        syncStatus: SyncStatus.failed,
        lastAttemptAt: DateTime.utc(2026, 1, 5),
        nextRetryAt: DateTime.utc(2026, 1, 5, 0, 0, 5),
        lastSyncError: 'Upload failed',
        retryCount: 1,
      );
      await repository.update(failed);
      expect(await events.moveNext(), true);
      expect(events.current, [failed]);
      await events.cancel();
      final pending = visit.copyWith(id: 'pending');
      await repository.save(pending);
      final synced = visit.copyWith(
        id: 'synced',
        syncStatus: SyncStatus.synced,
        lastAttemptAt: DateTime.utc(2026, 1, 5),
        syncedAt: DateTime.utc(2026, 1, 5, 0, 0, 1),
      );
      await repository.save(synced);
      await Hive.close();
      await open();
      final saved = await repository.watchVisits().first;
      expect(saved, hasLength(3));
      expect(saved, unorderedEquals([pending, failed, synced]));
      expect(saved.every((record) => record.createdAt.isUtc), isTrue);
      expect(
        saved
            .singleWhere((record) => record.id == failed.id)
            .lastAttemptAt
            ?.isUtc,
        isTrue,
      );
      expect(
        await repository.getOutstandingVisits(),
        unorderedEquals([failed, visit.copyWith(id: 'pending')]),
      );
      expect(failed.copyWith(clearLastAttemptAt: true).lastAttemptAt, isNull);
    },
  );
  test('invalid data surfaces an error and remains untouched', () async {
    await box.put('test', {'bad': true});
    await expectLater(repository.watchVisits().first, throwsFormatException);
    await expectLater(repository.update(visit), throwsFormatException);
    expect(box.get('test'), {'bad': true});
  });
}
