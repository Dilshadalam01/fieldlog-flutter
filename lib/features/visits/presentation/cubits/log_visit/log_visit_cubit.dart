import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:uuid/uuid.dart';

import '../../../domain/entities/visit.dart';
import '../../../domain/enums/visit_outcome.dart';
import '../../../domain/repositories/visit_repository.dart';
import 'log_visit_state.dart';

final class LogVisitCubit extends Cubit<LogVisitState> {
  LogVisitCubit(this._repository, this._onSaved, {this.now = DateTime.now})
    : super(const LogVisitState(Submission.initial));
  final void Function() _onSaved;
  final DateTime Function() now;
  final VisitRepository _repository;

  Future<void> submit(
    String shopName,
    VisitOutcome? outcome,
    String note,
  ) async {
    if (state.busy) return;
    final name = shopName.trim();
    if (name.isEmpty || outcome == null) {
      emit(
        LogVisitState(
          Submission.initial,
          invalidName: name.isEmpty,
          missingOutcome: outcome == null,
        ),
      );
      return;
    }
    emit(const LogVisitState(Submission.saving));
    try {
      await _repository.save(
        Visit(
          id: const Uuid().v4(),
          shopName: name,
          outcome: outcome,
          note: note.trim(),
          createdAt: now().toUtc(),
        ),
      );
    } catch (error, stack) {
      if (!isClosed) {
        addError(error, stack);
        emit(const LogVisitState(Submission.failure));
      }
      return;
    }
    if (!isClosed) emit(const LogVisitState(Submission.success));
    _onSaved();
  }
}
