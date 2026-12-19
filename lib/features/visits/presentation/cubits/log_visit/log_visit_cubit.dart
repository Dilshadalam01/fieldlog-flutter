import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:uuid/uuid.dart';

import '../../../domain/entities/visit.dart';
import '../../../domain/enums/visit_outcome.dart';
import '../../../domain/repositories/photo_storage.dart';
import '../../../domain/repositories/visit_repository.dart';
import 'log_visit_state.dart';

final class LogVisitCubit extends Cubit<LogVisitState> {
  LogVisitCubit(
    this._repository,
    this._onSaved, {
    required this.camera,
    required this.photos,
    this.now = DateTime.now,
  }) : super(const LogVisitState(Submission.initial));
  final void Function() _onSaved;
  final DateTime Function() now;
  final VisitRepository _repository;
  final CapturePhoto camera;
  final PhotoStorage photos;

  Future<void> capturePhoto() async {
    if (isClosed || state.busy) return;
    emit(state.copyWith(capturing: true, clearIssue: true));
    try {
      final path = await camera();
      if (!isClosed) emit(state.copyWith(capturing: false, photoPath: path));
    } catch (error) {
      if (!isClosed) {
        emit(
          state.copyWith(
            capturing: false,
            photoIssue: error is CameraUnavailable
                ? PhotoIssue.unavailable
                : PhotoIssue.capture,
          ),
        );
      }
    }
  }

  void removePhoto() {
    if (!isClosed && !state.busy) {
      emit(state.copyWith(clearPhoto: true, clearIssue: true));
    }
  }

  Future<void> submit(
    String shopName,
    VisitOutcome? outcome,
    String note,
  ) async {
    if (isClosed || state.busy) return;
    final source = state.photoPath;
    final name = shopName.trim();
    if (name.isEmpty || outcome == null) {
      emit(
        LogVisitState(
          Submission.initial,
          invalidName: name.isEmpty,
          missingOutcome: outcome == null,
          photoPath: source,
        ),
      );
      return;
    }
    emit(LogVisitState(Submission.saving, photoPath: source));
    final id = const Uuid().v4();
    String? reference;
    if (source != null) {
      try {
        reference = await photos.store(source, id);
      } catch (_) {
        if (!isClosed) {
          emit(
            LogVisitState(
              Submission.initial,
              photoPath: source,
              photoIssue: PhotoIssue.storage,
            ),
          );
        }
        return;
      }
    }
    final visit = Visit(
      id: id,
      shopName: name,
      outcome: outcome,
      note: note.trim(),
      createdAt: now().toUtc(),
      photoPath: reference,
    );
    try {
      await _repository.save(visit);
    } catch (error, stack) {
      final saved = reference != null && await _checkWrite(visit, reference);
      if (!saved) {
        if (!isClosed) {
          addError(error, stack);
          emit(LogVisitState(Submission.failure, photoPath: source));
        }
        return;
      }
    }
    if (!isClosed) emit(LogVisitState(Submission.success, photoPath: source));
    _onSaved();
  }

  // Never roll back a file if its Hive write may have committed.
  Future<bool> _checkWrite(Visit visit, String reference) async {
    try {
      final visits = await _repository.watchVisits().first;
      if (visits.any((v) => v.photoPath == reference)) {
        return visits.any((v) => v.id == visit.id && v.photoPath == reference);
      }
      await photos.discardUncommitted(reference);
    } catch (_) {
      if (!isClosed) addError(StateError('Could not verify photo cleanup'));
    }
    return false;
  }
}
