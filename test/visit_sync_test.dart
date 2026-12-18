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

class _Remote implements VisitRemote {
  final calls = <String>[];
  final started = Completer<void>();
  Completer<void>? gate;
  bool fail = false;
  @override
  Future<void> upload(Visit visit) async {
    calls.add(visit.id);
    if (!started.isCompleted) started.complete();
    await gate?.future;
    if (fail) throw StateError('Offline');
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
    Hive.init(dir.path);
    addTearDown(() async {
      sync.dispose();
      await Hive.close();
      await dir.delete(recursive: true);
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
}
