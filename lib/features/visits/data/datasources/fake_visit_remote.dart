import '../../domain/entities/visit.dart';
import '../../domain/services/visit_remote.dart';

final class FakeVisitRemote implements VisitRemote {
  FakeVisitRemote({
    this.mode = const String.fromEnvironment(
      'FIELDLOG_SYNC',
      defaultValue: 'success',
    ),
    this.latency = const Duration(milliseconds: 900),
  });

  final String mode;
  final Duration latency;
  final _accepted = <String>{};

  @override
  Future<void> upload(Visit visit) async {
    await Future<void>.delayed(latency);
    if (_accepted.contains(visit.id)) return;
    if (mode == 'fail' || (mode == 'once' && visit.retryCount == 0)) {
      throw StateError('Simulated upload failure');
    }
    _accepted.add(visit.id);
  }
}
