import 'dart:async';
import 'dart:io';

import 'package:fieldlog/features/visits/data/datasources/fake_visit_remote.dart';
import 'package:fieldlog/features/visits/data/datasources/visit_local_source.dart';
import 'package:fieldlog/features/visits/data/repositories/local_visit_repository.dart';
import 'package:fieldlog/features/visits/domain/entities/visit.dart';
import 'package:fieldlog/features/visits/domain/enums/sync_status.dart';
import 'package:fieldlog/features/visits/domain/enums/visit_outcome.dart';
import 'package:fieldlog/features/visits/domain/services/visit_remote.dart';
import 'package:fieldlog/features/visits/domain/services/visit_sync_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';

import '../../../helpers/memory_visit_repository.dart';

class _Remote implements VisitRemote {
  final uploads = <Visit>[];
  List<String> get calls => uploads.map((v) => v.id).toList();
  final failingIds = <String>{};
  final started = Completer<void>();
  Completer<void>? gate;
  bool fail = false;
  @override
  Future<void> upload(Visit visit) async {
    uploads.add(visit);
    if (!started.isCompleted) started.complete();
    await gate?.future;
    if (fail || failingIds.contains(visit.id)) throw StateError('Offline');
  }
}

void main() {
  late DateTime now;
  late LocalVisitRepository repo;
  late VisitSyncService sync;
  late _Remote remote;
  late Box<dynamic> box;
  final visit = Visit(
    id: 'old',
    shopName: 'Market',
    note: 'Keep me',
    outcome: VisitOutcome.noOrder,
    createdAt: DateTime.utc(2024),
  );
  final errors = <Object>[];
  Future<void> open({
    VisitRemote? api,
    Duration timeout = const Duration(seconds: 10),
  }) async {
    box = await Hive.openBox<dynamic>('visits', crashRecovery: false);
    repo = LocalVisitRepository(VisitLocalSource(box));
    sync = VisitSyncService(
      repo,
      api ?? remote,
      now: () => now,
      timeout: timeout,
      onError: (e, s) => errors.add(e),
    );
  }

  Future<Visit> read() async => (await repo.watchVisits().first).single;
  setUp(() async {
    now = DateTime.utc(2026);
    remote = _Remote();
    errors.clear();
    final dir = await Directory.systemTemp.createTemp('fieldlog_sync_');
    addTearDown(() => dir.delete(recursive: true));
    Hive.init(dir.path);
    addTearDown(() async {
      sync.dispose();
      await Hive.close();

      expect(errors, isEmpty);
    });
    await open();
  });

  test(
    'legacy records and interrupted uploads recover, synced visits are skipped',
    () async {
      await box.put('old', {
        'id': 'old',
        'shopName': 'Market',
        'note': 'Keep me',
        'outcome': 'noOrder',
        'createdAt': visit.createdAt.microsecondsSinceEpoch,
      });
      expect(await read(), visit);
      await repo.save(
        visit.copyWith(id: 'busy', syncStatus: SyncStatus.syncing),
      );
      await repo.save(
        visit.copyWith(id: 'done', syncStatus: SyncStatus.synced),
      );
      await sync.sync();
      await sync.sync();
      expect(remote.calls, unorderedEquals(['old', 'busy']));
      expect(await repo.getOutstandingVisits(), isEmpty);
    },
  );
  test(
    'failure persists original data and retry succeeds only when due',
    () async {
      sync.dispose();
      await open(
        api: FakeVisitRemote(mode: 'once', latency: Duration.zero),
      );
      await repo.save(visit);
      await sync.sync();
      final failed = await read();
      expect(
        failed,
        visit.copyWith(
          syncStatus: SyncStatus.failed,
          lastAttemptAt: now,
          retryCount: 1,
          nextRetryAt: now.add(const Duration(seconds: 5)),
          lastSyncError: 'Upload failed',
        ),
      );
      await sync.sync();
      expect(await read(), failed);
      now = failed.nextRetryAt!;
      await sync.sync();
      expect(
        await read(),
        failed.copyWith(
          syncStatus: SyncStatus.synced,
          lastAttemptAt: now,
          syncedAt: now,
          clearFailure: true,
        ),
      );
    },
  );
  test(
    'bounded retries survive restart and allow immediate manual recovery',
    () async {
      remote.fail = true;
      await repo.save(visit);
      for (final seconds in [5, 15, 30]) {
        await sync.sync();
        expect((await read()).nextRetryAt, now.add(Duration(seconds: seconds)));
        now = now.add(Duration(seconds: seconds));
      }
      await sync.sync();
      expect((await read()).nextRetryAt, isNull);
      sync.dispose();
      await Hive.close();
      await open();
      await sync.sync();
      expect(remote.calls, hasLength(4));
      remote.fail = false;
      await Future.wait([
        sync.retry(['old']),
        sync.retry(['old']),
      ]);
      expect(remote.calls, hasLength(5));
      expect((await read()).syncStatus, SyncStatus.synced);
    },
  );
  test('triggers during upload coalesce and later saves are picked up sequentially', () async {
    final gate = remote.gate = Completer<void>();
    await repo.save(visit);
    final running = sync.sync();
    await remote.started.future;
    expect((await read()).syncStatus, SyncStatus.syncing);
    await repo.save(visit.copyWith(id: 'new'));
    final second = sync.sync();
    final third = sync.retry(['old']);
    expect(remote.calls, ['old']);
    gate.complete();
    await Future.wait([running, second, third]);
    expect(remote.calls, ['old', 'new']);
  });
  test('request timeout preserves the visit and schedules recovery', () async {
    sync.dispose();
    await open(timeout: Duration.zero);
    final gate = remote.gate = Completer<void>();
    await repo.save(visit);
    await sync.sync();
    gate.complete();
    expect((await read()).lastSyncError, 'Request timed out');
    expect((await read()).note, visit.note);
  });
  test('one failed upload does not block other visits', () async {
    sync.dispose();
    await open(
      api: FakeVisitRemote(mode: 'once', latency: Duration.zero),
    );
    await repo.save(visit);
    await repo.save(visit.copyWith(id: 'second', retryCount: 1));
    await sync.sync();
    expect((await repo.getOutstandingVisits()).single.id, 'old');
  });
  test('read errors are reported and malformed data stays unchanged', () async {
    await box.put('old', {'bad': true});
    await sync.sync();
    expect(errors.single, isA<FormatException>());
    errors.clear();
    expect(box.get('old'), {'bad': true});
  });

  group('upload reliability', () {
    test(
      'a late success after timeout is reconciled without resending',
      () async {
        sync.dispose();
        await open(timeout: Duration.zero);
        final gate = remote.gate = Completer<void>();
        await repo.save(visit);
        await sync.sync();
        final failed = await read();
        expect(failed.lastSyncError, 'Request timed out');
        gate.complete();
        await gate.future;
        now = failed.nextRetryAt!;
        await sync.sync();
        expect(remote.calls, [visit.id]);
        expect((await read()).syncStatus, SyncStatus.synced);
      },
    );

    test('failed concurrent upload releases the lock and retry sends the same UUID exactly once', () async {
      final original = visit.copyWith(
        photoPath: 'visit_photos/shop.jpg',
        id: 'e030ce02-c234-4495-850f-385cf5e8e551',
      );
      final gate = remote.gate = Completer<void>();
      remote.fail = true;
      await repo.save(original);
      final first = sync.sync();
      await remote.started.future;
      final second = sync.sync();
      final third = sync.retry([original.id]);
      expect(remote.calls, [original.id]);
      gate.complete();
      await Future.wait([first, second, third]);
      final failed = original.copyWith(
        syncStatus: SyncStatus.failed,
        retryCount: 1,
        lastAttemptAt: now,
        nextRetryAt: now.add(const Duration(seconds: 5)),
        lastSyncError: 'Upload failed',
      );
      expect(await read(), failed);
      expect(remote.calls, [original.id]);
      remote.fail = false;
      now = now.add(const Duration(seconds: 1));
      await sync.retry([original.id]);
      final synced = failed.copyWith(
        syncStatus: SyncStatus.synced,
        lastAttemptAt: now,
        syncedAt: now,
        clearFailure: true,
      );
      expect(await read(), synced);
      expect(
        remote.uploads.last,
        failed.copyWith(
          syncStatus: SyncStatus.syncing,
          lastAttemptAt: now,
          clearFailure: true,
        ),
      );
      await sync.sync();
      expect(await read(), synced);
      expect(box.keys, [original.id]);
      expect(remote.calls, [original.id, original.id]);
    });

    test(
      'mixed batch retries eligible failures and preserves untouched records',
      () async {
        final a = visit.copyWith(id: 'a');
        final b = visit.copyWith(
          id: 'b',
          syncStatus: SyncStatus.failed,
          retryCount: 1,
          nextRetryAt: now,
          lastSyncError: 'Offline',
        );
        final c = visit.copyWith(
          id: 'c',
          syncStatus: SyncStatus.synced,
          syncedAt: now,
        );
        for (final item in [a, b, c]) {
          await repo.save(item);
        }
        remote.failingIds.add(a.id);
        await sync.sync();
        expect(remote.calls, ['a', 'b']);
        expect(
          await repo.watchVisits().first,
          unorderedEquals([
            a.copyWith(
              syncStatus: SyncStatus.failed,
              retryCount: 1,
              lastAttemptAt: now,
              lastSyncError: 'Upload failed',
              nextRetryAt: now.add(const Duration(seconds: 5)),
            ),
            b.copyWith(
              syncStatus: SyncStatus.synced,
              lastAttemptAt: now,
              syncedAt: now,
              clearFailure: true,
            ),
            c,
          ]),
        );
      },
    );
  });

  test(
    'a failed local sync commit is retried without a second upload',
    () async {
      final storage = MemoryVisitRepository()..failSyncCommit = true;
      addTearDown(storage.changes.close);
      final service = VisitSyncService(
        storage,
        remote,
        now: () => now,
        onError: (e, s) => errors.add(e),
      );
      addTearDown(service.dispose);
      await storage.save(visit);
      await service.sync();
      expect(errors.single, isA<StateError>());
      errors.clear();
      expect(storage.visits.single.syncStatus, SyncStatus.syncing);
      storage.failSyncCommit = false;
      await service.sync();
      expect(
        storage.visits.single,
        visit.copyWith(
          syncStatus: SyncStatus.synced,
          lastAttemptAt: now,
          syncedAt: now,
        ),
      );
      expect(remote.calls, [visit.id]);
    },
  );
}
