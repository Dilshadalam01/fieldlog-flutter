import 'dart:async';

import 'package:fieldlog/features/visits/domain/entities/visit.dart';

import 'package:fieldlog/features/visits/domain/enums/sync_status.dart';
import 'package:fieldlog/features/visits/domain/enums/visit_outcome.dart';
import 'package:fieldlog/features/visits/presentation/cubits/log_visit/log_visit_cubit.dart';
import 'package:fieldlog/features/visits/presentation/cubits/log_visit/log_visit_state.dart';
import 'package:fieldlog/features/visits/domain/repositories/photo_storage.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../helpers/memory_photo_storage.dart';

import '../../../../helpers/memory_visit_repository.dart';

void main() {
  group('LogVisitCubit', () {
    late MemoryVisitRepository repo;
    late LogVisitCubit cubit;
    late int triggers;
    late MemoryPhotoStorage photos;
    late CapturePhoto capture;
    final time = DateTime(2026, 2, 14, 12, 35);
    const outcome = VisitOutcome.orderPlaced;
    const saving = LogVisitState(Submission.saving);
    const success = LogVisitState(Submission.success);
    setUp(() {
      triggers = 0;
      repo = MemoryVisitRepository();
      photos = MemoryPhotoStorage();
      capture = () async => 'draft.jpg';
      cubit = LogVisitCubit(
        repo,
        () => triggers++,
        now: () => time,
        photos: photos,
        camera: () => capture(),
      );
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

    test(
      'cancelled or denied retake preserves the selection until removal',
      () async {
        await cubit.capturePhoto();
        expect(cubit.state.photoPath, 'draft.jpg');
        capture = () async => null;
        await cubit.capturePhoto();
        expect(cubit.state.photoIssue, isNull);
        expect(cubit.state.photoPath, 'draft.jpg');
        capture = () async => throw const CameraUnavailable();
        await cubit.capturePhoto();
        expect(cubit.state.photoIssue, PhotoIssue.unavailable);
        expect(cubit.state.photoPath, 'draft.jpg');
        capture = () async => 'new.jpg';
        await cubit.capturePhoto();
        expect(cubit.state.photoPath, 'new.jpg');
        cubit.removePhoto();
        expect(cubit.state.photoPath, isNull);
        await cubit.submit('Shop', outcome, '');
        expect(repo.visits.single.photoPath, isNull);
        expect(photos.files, isEmpty);
      },
    );
    test('capture blocks duplicate launches and submission, then ignores a late result', () async {
      final gate = Completer<String?>();
      var calls = 0;
      capture = () {
        calls++;
        return gate.future;
      };
      final pending = cubit.capturePhoto();
      await cubit.capturePhoto();
      await cubit.submit('Market', outcome, '');
      expect(repo.writes, 0);
      expect(calls, 1);
      await cubit.close();
      gate.complete('late.jpg');
      await pending;
      expect(cubit.state.photoPath, isNull);
    });
    test(
      'photo write failure retains draft for retry before local save',
      () async {
        photos.fail = true;
        await cubit.capturePhoto();
        await cubit.submit('Market', outcome, 'note');
        expect(cubit.state.photoIssue, PhotoIssue.storage);
        expect(cubit.state.photoPath, 'draft.jpg');
        expect(repo.writes, 0);
        expect(triggers, 0);
        photos.fail = false;
        await cubit.submit('Market', outcome, 'note');
        final saved = repo.visits.single;
        expect(saved.photoPath, 'visit_photos/${saved.id}.jpg');
        expect(photos.files[saved.photoPath], 'draft.jpg');
        expect(triggers, 1);
      },
    );
    test(
      'failed visit write rolls back only the new file and permits retry',
      () async {
        photos.files['other'] = 'saved.jpg';
        repo.fail = true;
        await cubit.capturePhoto();
        await cubit.submit('Market', outcome, 'note');
        expect(cubit.state.status, Submission.failure);
        expect(cubit.state.photoPath, 'draft.jpg');
        expect(photos.files, {'other': 'saved.jpg'});
        repo.fail = false;
        await cubit.submit('Market', outcome, 'note');
        expect(photos.files[repo.visits.single.photoPath], 'draft.jpg');
        expect(triggers, 1);
      },
    );

    test(
      'confirmed visit is kept when a write reports an error after committing',
      () async {
        final committed = _CommitThenError();
        addTearDown(committed.changes.close);
        final form = LogVisitCubit(
          committed,
          () => triggers++,
          camera: capture,
          photos: photos,
          now: () => time,
        );
        addTearDown(form.close);
        await form.capturePhoto();
        await form.submit('Market', outcome, 'note');
        expect(form.state.status, Submission.success);
        expect(photos.files[committed.visits.single.photoPath], 'draft.jpg');
        expect(triggers, 1);
      },
    );
  });
}

class _CommitThenError extends MemoryVisitRepository {
  @override
  Future<void> save(Visit visit) async {
    await super.save(visit);
    throw StateError('Missing write acknowledgement');
  }
}
