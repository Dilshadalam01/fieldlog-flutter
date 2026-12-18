import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../domain/entities/visit.dart';
import '../../../domain/repositories/visit_repository.dart';
import 'today_state.dart';

final class TodayCubit extends Cubit<TodayState> {
  TodayCubit(this._repository, {DateTime Function() now = DateTime.now})
    : _now = now,
      super(TodayState(now().toLocal(), TodayStatus.loading)) {
    reload();
  }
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

  void _display(TodayStatus status) {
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
    emit(TodayState(day, status, visits));
  }

  @override
  Future<void> close() async {
    _timer?.cancel();
    final subscription = _subscription;
    final cancellation = subscription == null ? null : _cancel(subscription);
    await super.close();
    await cancellation;
  }
}
