import 'package:fieldlog/features/visits/data/datasources/fake_visit_remote.dart';
import 'package:fieldlog/features/visits/domain/entities/visit.dart';
import 'package:fieldlog/features/visits/domain/enums/sync_status.dart';
import 'package:fieldlog/features/visits/domain/enums/visit_outcome.dart';
import 'package:fieldlog/features/visits/presentation/cubits/today/today_cubit.dart';
import 'package:fieldlog/features/visits/presentation/cubits/today/today_state.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../helpers/memory_visit_repository.dart';

void main() {
  group('TodayCubit', () {
    late MemoryVisitRepository repo;
    late DateTime now;
    final midnight = DateTime(2026, 3, 10);
    final tomorrow = DateTime(2026, 3, 11);
    final first = Visit(
      id: 'a',
      shopName: 'Market',
      outcome: VisitOutcome.noOrder,
      createdAt: midnight.toUtc(),
      syncStatus: SyncStatus.synced,
    );
    setUp(() {
      now = midnight;
      repo = MemoryVisitRepository();
      addTearDown(() => repo.changes.close());
    });
    TodayCubit create() {
      final cubit = TodayCubit(
        repo,
        FakeVisitRemote(mode: 'success', latency: Duration.zero),
        now: () => now,
      );
      addTearDown(() => expect(repo.changes.hasListener, isFalse));
      addTearDown(cubit.close);
      return cubit;
    }

    testWidgets(
      'loading, empty, reactive additions, read failure and recovery',
      (t) async {
        final cubit = create();
        expect(cubit.state.status, TodayStatus.loading);
        await t.pump();
        expect(cubit.state, TodayState(midnight, TodayStatus.ready));
        await repo.save(first);
        await t.pump();
        expect(cubit.state.visits, [first]);
        repo.changes.addError(StateError('Unavailable'));
        await t.pump();
        expect(cubit.state.status, TodayStatus.failure);
        cubit.reload();
        await t.pump();
        expect(
          cubit.state,
          TodayState(midnight, TodayStatus.ready, visits: [first]),
        );
      },
    );

    testWidgets(
      'local day is half-open, sorted newest first and refreshed at midnight and resume',
      (t) async {
        const tick = Duration(microseconds: 1);
        now = tomorrow.subtract(tick);
        final yesterday = first.copyWith(
          id: 'before',
          createdAt: midnight.subtract(tick).toUtc(),
        );
        final last = first.copyWith(
          id: 'last',
          createdAt: now.toUtc(),
          syncStatus: SyncStatus.failed,
          retryCount: 4,
        );
        final next = first.copyWith(id: 'next', createdAt: tomorrow.toUtc());
        final middle = last.copyWith(
          id: 'middle',
          createdAt: DateTime(2026, 3, 10, 12).toUtc(),
        );
        repo.visits.addAll([first, next, last, yesterday, middle]);
        final cubit = create();
        await t.pump();
        expect(cubit.state.visits, [last, middle, first]);
        expect(cubit.state.total, 3);
        expect(cubit.state.synced, 1);
        expect(cubit.state.outstanding, 2);
        now = tomorrow;
        await t.pump(tick);
        expect(cubit.state.visits, [next]);
        expect(cubit.state.olderFailures, 2);
        cubit.pause();
        now = DateTime(2026, 3, 9, 12);
        cubit.resume();
        await t.pump();
        expect(cubit.state.visits, [yesterday]);
      },
    );
  });
}
