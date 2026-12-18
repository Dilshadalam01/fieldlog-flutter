import 'package:equatable/equatable.dart';

import '../enums/sync_status.dart';
import '../enums/visit_outcome.dart';

final class Visit extends Equatable {
  Visit({
    required this.id,
    required this.shopName,
    required this.outcome,
    this.note = '',
    required DateTime createdAt,
    this.syncStatus = SyncStatus.pending,
    this.retryCount = 0,
    DateTime? lastAttemptAt,
  }) : createdAt = createdAt.toUtc(),
       lastAttemptAt = lastAttemptAt?.toUtc();

  final String id;
  final String shopName;
  final VisitOutcome outcome;
  final String note;
  final DateTime createdAt;
  final SyncStatus syncStatus;
  final int retryCount;
  final DateTime? lastAttemptAt;

  Visit copyWith({
    String? id,
    String? shopName,
    VisitOutcome? outcome,
    String? note,
    DateTime? createdAt,
    SyncStatus? syncStatus,
    int? retryCount,
    DateTime? lastAttemptAt,
    bool clearLastAttemptAt = false,
  }) => Visit(
    id: id ?? this.id,
    shopName: shopName ?? this.shopName,
    outcome: outcome ?? this.outcome,
    note: note ?? this.note,
    createdAt: createdAt ?? this.createdAt,
    syncStatus: syncStatus ?? this.syncStatus,
    retryCount: retryCount ?? this.retryCount,
    lastAttemptAt: clearLastAttemptAt
        ? null
        : lastAttemptAt ?? this.lastAttemptAt,
  );

  @override
  List<Object?> get props => [
    id,
    shopName,
    outcome,
    note,
    createdAt,
    syncStatus,
    retryCount,
    lastAttemptAt,
  ];
}
