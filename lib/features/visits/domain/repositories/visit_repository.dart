import '../entities/visit.dart';

abstract interface class VisitRepository {
  Stream<List<Visit>> watchVisits();
  Future<void> save(Visit visit);
  Future<List<Visit>> getOutstandingVisits();
  Future<void> update(Visit visit);
}
