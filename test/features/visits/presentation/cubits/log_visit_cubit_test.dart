import 'dart:async';

import 'package:fieldlog/features/visits/domain/enums/sync_status.dart';
import 'package:fieldlog/features/visits/domain/enums/visit_outcome.dart';
import 'package:fieldlog/features/visits/presentation/cubits/log_visit/log_visit_cubit.dart';
import 'package:fieldlog/features/visits/presentation/cubits/log_visit/log_visit_state.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../helpers/memory_visit_repository.dart';

void main() {
  group('LogVisitCubit', () {
    late MemoryVisitRepository repo;
    late LogVisitCubit cubit;
    late int triggers;
    final time = DateTime(2026, 2, 14, 12, 35);
    const outcome = VisitOutcome.orderPlaced;
    const saving = LogVisitState(Submission.saving);
    const success = LogVisitState(Submission.success);
    setUp(() {
      triggers = 0;
      repo = MemoryVisitRepository();
      cubit = LogVisitCubit(repo, () => triggers++, now: () => time);
      addTearDown(repo.changes.close);
      addTearDown(cubit.close);
    });

    test('initial state and validation prevent invalid writes', () async {
      expect(cubit.state, const LogVisitState(Submission.initial));
      for (final name in ['', '  \t ']) {
        await cubit.submit(name, outcome, '');
        expect(
          cubit.state,
          const LogVisitState(Submission.initial, invalidName: true),
        );
      }
      await cubit.submit('Market', null, '');
      expect(
        cubit.state,
        const LogVisitState(Submission.initial, missingOutcome: true),
      );
      expect(repo.writes, 0);
      expect(triggers, 0);
    });

    test(
      'a blocked save emits saving once and starts sync only after persistence',
      () async {
        final gate = repo.gate = Completer<void>();
        final states = expectLater(
          cubit.stream,
          emitsInOrder([saving, success, emitsDone]),
        );
        final pending = cubit.submit(' Shop ', outcome, '  restock  ');
        await cubit.submit('Duplicate', outcome, '');
        expect(cubit.state, saving);
        expect(repo.writes, 1);
        expect(triggers, 0);
        gate.complete();
        await pending;
        await cubit.submit('Duplicate', outcome, '');
        await cubit.close();
        await states;
        expect(repo.writes, 1);
        expect(triggers, 1);
        final visit = repo.visits.single;
        expect(visit.shopName, 'Shop');
        expect(visit.note, 'restock');
        expect(visit.outcome, outcome);
        expect(
          visit.id,
          matches(
            RegExp(
              r'^[a-f0-9]{8}-[a-f0-9]{4}-4[a-f0-9]{3}-[89ab][a-f0-9]{3}-[a-f0-9]{12}$',
            ),
          ),
        );
        expect(visit.createdAt, time.toUtc());
        expect(visit.createdAt.isUtc, isTrue);
        expect(visit.syncStatus, SyncStatus.pending);
        expect(visit.retryCount, 0);
      },
    );

    test(
      'failed local save does not trigger sync and can be retried with no note',
      () async {
        repo.fail = true;
        final states = expectLater(
          cubit.stream,
          emitsInOrder([
            saving,
            const LogVisitState(Submission.failure),
            saving,
            success,
          ]),
        );
        await cubit.submit('Shop', outcome, '');
        expect(cubit.state.status, Submission.failure);
        expect(repo.visits, isEmpty);
        expect(triggers, 0);
        repo.fail = false;
        await cubit.submit('Shop', outcome, '');
        await states;
        expect(repo.writes, 2);
        expect(repo.visits.single.note, isEmpty);
        expect(triggers, 1);
      },
    );
  });
}
