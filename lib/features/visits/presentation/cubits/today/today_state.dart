import 'package:equatable/equatable.dart';

import '../../../domain/entities/visit.dart';
import '../../../domain/enums/sync_status.dart';

enum TodayStatus { loading, ready, failure }

final class TodayState extends Equatable {
  TodayState(
    this.day,
    this.status, {
    List<Visit> visits = const [],
    this.storageError = false,
    this.olderFailures = 0,
  }) : visits = List.unmodifiable(visits),
       synced = visits.where((v) => v.syncStatus == SyncStatus.synced).length;

  final bool storageError;
  final int olderFailures;
  Iterable<String> get failedIds =>
      visits.where((v) => v.syncStatus == SyncStatus.failed).map((v) => v.id);
  final DateTime day;
  final TodayStatus status;
  final List<Visit> visits;
  final int synced;
  int get total => visits.length;
  int get outstanding => total - synced;

  @override
  List<Object> get props => [day, status, visits, storageError, olderFailures];
}
