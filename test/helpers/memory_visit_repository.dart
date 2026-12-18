import 'dart:async';

import 'package:fieldlog/features/visits/domain/entities/visit.dart';
import 'package:fieldlog/features/visits/domain/enums/sync_status.dart';
import 'package:fieldlog/features/visits/domain/repositories/visit_repository.dart';

class MemoryVisitRepository implements VisitRepository {
  late final changes = StreamController<List<Visit>>.broadcast();
  final visits = <Visit>[];
  int writes = 0;
  bool fail = false;
  bool failSyncCommit = false;
  Completer<void>? gate;

  @override
  Stream<List<Visit>> watchVisits() => Stream.multi((controller) {
    final subscription = changes.stream.listen(
      controller.add,
      onError: controller.addError,
    );
    controller.onCancel = subscription.cancel;
    controller.add(List.of(visits));
  });

  @override
  Future<void> save(Visit visit) async {
    writes++;
    await gate?.future;
    if (fail) throw StateError('Storage unavailable');
    visits.add(visit);
    changes.add(List.of(visits));
  }

  @override
  Future<void> update(Visit visit) async {
    if (failSyncCommit && visit.syncStatus == SyncStatus.synced) {
      throw StateError('Disk full');
    }
    visits[visits.indexWhere((v) => v.id == visit.id)] = visit;
    changes.add(List.of(visits));
  }

  @override
  Future<List<Visit>> getOutstandingVisits() async =>
      visits.where((v) => v.syncStatus != SyncStatus.synced).toList();
}
