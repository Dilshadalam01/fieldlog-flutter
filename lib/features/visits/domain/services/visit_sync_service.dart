import 'dart:async';

import '../entities/visit.dart';
import '../enums/sync_status.dart';
import '../repositories/visit_repository.dart';
import 'visit_remote.dart';

final class VisitSyncService {
  VisitSyncService(
    this._repository,
    this._remote, {
    required this.onError,
    this.now = DateTime.now,
    this.timeout = const Duration(seconds: 10),
  });

  final VisitRepository _repository;
  final VisitRemote _remote;
  final DateTime Function() now;
  final void Function(Object, StackTrace) onError;
  final Duration timeout;
  static const _delays = [
    Duration(seconds: 5),
    Duration(seconds: 15),
    Duration(seconds: 30),
  ];
  final _manual = <String>{};
  final _uploads = <String, Future<void>>{};
  Timer? _timer;
  Future<void>? _running;
  String? _current;
  bool _again = false;
  bool _active = true;
  bool _disposed = false;

  void pause() {
    _active = false;
    _timer?.cancel();
  }

  void resume() {
    if (_disposed) return;
    _active = true;
    unawaited(sync());
  }

  void dispose() {
    _disposed = true;
    pause();
    _manual.clear();
    _uploads.clear();
  }

  Future<void> retry(Iterable<String> ids) {
    if (!_active) return Future.value();
    _manual.addAll(ids.where((id) => id != _current));
    return sync();
  }

  // Coalesce triggers, but rescan after a save that arrived mid-upload.
  Future<void> sync() {
    if (!_active) return Future.value();
    _again = true;
    return _running ??= Future.microtask(_drain);
  }

  Future<void> _drain() async {
    try {
      do {
        _again = false;
        _timer?.cancel();
        DateTime? earliest;
        final queue = await _repository.getOutstandingVisits();
        _manual.retainAll(queue.map((visit) => visit.id));
        for (final visit in queue) {
          if (!_active) return;
          if (visit.syncStatus == SyncStatus.synced) continue;
          final manual = _manual.remove(visit.id);
          if (visit.syncStatus == SyncStatus.failed && !manual) {
            if (visit.retryCount > _delays.length) continue;
            final due = visit.nextRetryAt;
            if (due != null && due.isAfter(now())) {
              if (earliest == null || due.isBefore(earliest)) earliest = due;
              continue;
            }
          }
          // A syncing record from an interrupted process is safe to replay by UUID.
          _current = visit.id;
          try {
            final due = await _upload(visit);
            if (due != null && (earliest == null || due.isBefore(earliest))) {
              earliest = due;
            }
          } catch (error, stack) {
            onError(error, stack);
          } finally {
            _current = null;
          }
        }
        if (_active && !_again && earliest != null) {
          _timer = Timer(earliest.difference(now()), sync);
        }
      } while (_active && _again);
    } catch (error, stack) {
      onError(error, stack);
    } finally {
      _running = null;
    }
  }

  Future<DateTime?> _upload(Visit visit) async {
    final sending = visit.copyWith(
      syncStatus: SyncStatus.syncing,
      lastAttemptAt: now(),
      clearFailure: true,
    );
    await _repository.update(sending);
    if (!_active) return null;
    try {
      // A timeout does not cancel the request. Keep successful results until
      // Hive confirms the status write, even if the response arrived late.
      final request = _uploads.putIfAbsent(
        visit.id,
        () => _remote.upload(sending).onError<Object>((error, stack) {
          _uploads.remove(visit.id);
          Error.throwWithStackTrace(error, stack);
        }),
      );
      await request.timeout(timeout);
    } catch (error) {
      if (_disposed) return null;
      final count = visit.retryCount + 1;
      final delay = count <= _delays.length ? _delays[count - 1] : null;
      final due = delay == null ? null : now().add(delay);
      await _repository.update(
        sending.copyWith(
          syncStatus: SyncStatus.failed,
          retryCount: count,
          nextRetryAt: due,
          lastSyncError: error is TimeoutException
              ? 'Request timed out'
              : 'Upload failed',
        ),
      );
      return due;
    }
    if (!_disposed) {
      await _repository.update(
        sending.copyWith(syncStatus: SyncStatus.synced, syncedAt: now()),
      );
      _uploads.remove(visit.id);
    }
    return null;
  }
}
