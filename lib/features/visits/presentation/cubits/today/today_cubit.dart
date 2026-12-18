import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../domain/entities/visit.dart';
import '../../../domain/enums/sync_status.dart';
import '../../../domain/repositories/visit_repository.dart';
import '../../../domain/services/visit_remote.dart';
import '../../../domain/services/visit_sync_service.dart';
import 'today_state.dart';

final class TodayCubit extends Cubit<TodayState> {
  TodayCubit(
    this._repository,
    VisitRemote remote, {
    DateTime Function() now = DateTime.now,
  }) : _now = now,
       super(TodayState(now().toLocal(), TodayStatus.loading)) {
    _sync = VisitSyncService(
      _repository,
      remote,
      onError: _storageError,
      now: now,
    );
    reload();
  }
  late final VisitSyncService _sync;

  void _storageError(Object error, StackTrace stack) {
    if (isClosed) return;
    addError(error, stack);
    _display(state.status, storageError: true);
  }

  void sync() => unawaited(_sync.sync());
  void retry(String id) => unawaited(_sync.retry([id]));
  void retryAll() => unawaited(_sync.retry(state.failedIds));
  void retryOlder() => unawaited(
    _sync.retry(
      _all
          .where(
            (v) =>
                v.createdAt.isBefore(state.day) &&
                v.syncStatus == SyncStatus.failed,
          )
          .map((v) => v.id),
    ),
  );
  void pause() => _sync.pause();
  void resume() {
    refreshDay();
    _sync.resume();
  }

  DateTime currentTime() => _now();
  final VisitRepository _repository;
  final DateTime Function() _now;
  StreamSubscription<List<Visit>>? _subscription;
  Timer? _timer;
  List<Visit> _all = const [];

  Future<void> _cancel(StreamSubscription<List<Visit>> subscription) async {
    try {
      await subscription.cancel();
    } catch (error, stack) {
      if (!isClosed) addError(error, stack);
    }
  }

  void reload() {
    emit(TodayState(_now().toLocal(), TodayStatus.loading));
    try {
      // Cancellation stops delivery immediately. Cleanup may finish later.
      final previous = _subscription;
      if (previous != null) unawaited(_cancel(previous));
      _subscription = _repository.watchVisits().listen((visits) {
        _all = visits;
        _display(TodayStatus.ready);
      }, onError: _fail);
      sync();
    } catch (error, stack) {
      _fail(error, stack);
    }
  }

  void _fail(Object error, StackTrace stack) {
    if (isClosed) return;
    addError(error, stack);
    _display(TodayStatus.failure);
  }

  void refreshDay() => _display(state.status);

  void _display(TodayStatus status, {bool? storageError}) {
    final now = _now().toLocal();
    final day = DateTime(now.year, now.month, now.day);
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    _timer?.cancel();
    _timer = Timer(tomorrow.difference(now), refreshDay);
    final visits = status == TodayStatus.ready
        ? _all
              .where(
                (visit) =>
                    !visit.createdAt.isBefore(day) &&
                    visit.createdAt.isBefore(tomorrow),
              )
              .toList()
        : <Visit>[];
    visits.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final olderFailures = _all
        .where(
          (v) => v.createdAt.isBefore(day) && v.syncStatus == SyncStatus.failed,
        )
        .length;
    emit(
      TodayState(
        day,
        status,
        visits: visits,
        storageError: storageError ?? state.storageError,
        olderFailures: olderFailures,
      ),
    );
  }

  @override
  Future<void> close() async {
    _timer?.cancel();
    _sync.dispose();
    final subscription = _subscription;
    final cancellation = subscription == null ? null : _cancel(subscription);
    await super.close();
    await cancellation;
  }
}
