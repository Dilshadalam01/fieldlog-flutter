import 'package:equatable/equatable.dart';

enum Submission { initial, saving, success, failure }

enum PhotoIssue { unavailable, capture, storage }

final class LogVisitState extends Equatable {
  const LogVisitState(
    this.status, {
    this.invalidName = false,
    this.missingOutcome = false,
    this.photoPath,
    this.capturing = false,
    this.photoIssue,
  });
  final Submission status;
  final bool invalidName;
  final bool missingOutcome;
  final String? photoPath;
  final bool capturing;
  final PhotoIssue? photoIssue;
  bool get busy =>
      capturing || status == Submission.saving || status == Submission.success;

  LogVisitState copyWith({
    String? photoPath,
    bool clearPhoto = false,
    bool? capturing,
    PhotoIssue? photoIssue,
    bool clearIssue = false,
  }) => LogVisitState(
    status,
    invalidName: invalidName,
    missingOutcome: missingOutcome,
    photoPath: clearPhoto ? null : photoPath ?? this.photoPath,
    capturing: capturing ?? this.capturing,
    photoIssue: clearIssue ? null : photoIssue ?? this.photoIssue,
  );

  @override
  List<Object?> get props => [
    status,
    invalidName,
    missingOutcome,
    photoPath,
    capturing,
    photoIssue,
  ];
}
