import 'package:equatable/equatable.dart';

enum Submission { initial, saving, success, failure }

final class LogVisitState extends Equatable {
  const LogVisitState(
    this.status, {
    this.invalidName = false,
    this.missingOutcome = false,
  });
  final Submission status;
  final bool invalidName;
  final bool missingOutcome;
  bool get busy => status == Submission.saving || status == Submission.success;
  @override
  List<Object> get props => [status, invalidName, missingOutcome];
}
