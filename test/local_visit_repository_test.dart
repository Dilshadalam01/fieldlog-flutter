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
    createdAt: DateTime(2026, 1, 4, 5, 6, 7, 8, 9),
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
        lastAttemptAt: DateTime.now(),
        retryCount: 1,
      );
      await repository.update(failed);
      expect(await events.moveNext(), true);
      expect(events.current, [failed]);
      await events.cancel();
      await repository.save(visit.copyWith(id: 'pending'));
      await repository.save(
        visit.copyWith(id: 'synced', syncStatus: SyncStatus.synced),
      );
      await Hive.close();
      await open();
      final saved = await repository.watchVisits().first;
      expect(saved, hasLength(3));
      expect(saved, contains(failed));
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
