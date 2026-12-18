import '../entities/visit.dart';

abstract interface class VisitRemote {
  /// Implementations must use visit.id as the idempotency key.
  Future<void> upload(Visit visit);
}
