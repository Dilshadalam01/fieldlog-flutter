import 'package:equatable/equatable.dart';

import '../enums/sync_status.dart';
import '../enums/visit_outcome.dart';

final class Visit extends Equatable {
  Visit({
    required this.id,
    required this.shopName,
    required this.outcome,
    this.note = '',
    this.photoPath,
    required DateTime createdAt,
    this.syncStatus = SyncStatus.pending,
    this.retryCount = 0,
    DateTime? lastAttemptAt,
    DateTime? syncedAt,
    DateTime? nextRetryAt,
    this.lastSyncError,
  }) : syncedAt = syncedAt?.toUtc(),
       nextRetryAt = nextRetryAt?.toUtc(),
       createdAt = createdAt.toUtc(),
       lastAttemptAt = lastAttemptAt?.toUtc();

  final String id;
  final String shopName;
  final VisitOutcome outcome;
  final String note;
  final String? photoPath;
  final DateTime createdAt;
  final SyncStatus syncStatus;
  final int retryCount;
  final DateTime? lastAttemptAt;
  final DateTime? syncedAt;
  final DateTime? nextRetryAt;
  final String? lastSyncError;

  Visit copyWith({
    String? id,
    String? shopName,
    VisitOutcome? outcome,
    String? note,
    String? photoPath,
    bool clearPhoto = false,
    DateTime? createdAt,
    SyncStatus? syncStatus,
    int? retryCount,
    DateTime? lastAttemptAt,
    DateTime? syncedAt,
    DateTime? nextRetryAt,
    String? lastSyncError,
    bool clearFailure = false,
    bool clearLastAttemptAt = false,
  }) => Visit(
    syncedAt: syncedAt ?? this.syncedAt,
    nextRetryAt: clearFailure ? null : nextRetryAt ?? this.nextRetryAt,
    lastSyncError: clearFailure ? null : lastSyncError ?? this.lastSyncError,
    id: id ?? this.id,
    shopName: shopName ?? this.shopName,
    outcome: outcome ?? this.outcome,
    note: note ?? this.note,
    photoPath: clearPhoto ? null : photoPath ?? this.photoPath,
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
    photoPath,
    createdAt,
    syncStatus,
    retryCount,
    lastAttemptAt,
    syncedAt,
    nextRetryAt,
    lastSyncError,
  ];
}
