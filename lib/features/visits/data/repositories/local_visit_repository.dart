import '../../domain/entities/visit.dart';
import '../../domain/enums/sync_status.dart';
import '../../domain/repositories/visit_repository.dart';
import '../datasources/visit_local_source.dart';

final class LocalVisitRepository implements VisitRepository {
  const LocalVisitRepository(this._source);
  final VisitLocalSource _source;
  @override
  Stream<List<Visit>> watchVisits() => _source.watch();
  @override
  Future<void> save(Visit visit) => _source.save(visit);
  @override
  Future<void> update(Visit visit) => _source.update(visit);
  @override
  Future<List<Visit>> getOutstandingVisits() async => _source
      .read()
      .where((v) => v.syncStatus != SyncStatus.synced)
      .toList(growable: false);
}
