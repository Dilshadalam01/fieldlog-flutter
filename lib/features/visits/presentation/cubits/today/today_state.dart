import 'package:equatable/equatable.dart';

import '../../../domain/entities/visit.dart';
import '../../../domain/enums/sync_status.dart';

enum TodayStatus { loading, ready, failure }

final class TodayState extends Equatable {
  TodayState(this.day, this.status, [List<Visit> visits = const []])
    : visits = List.unmodifiable(visits),
      synced = visits.where((v) => v.syncStatus == SyncStatus.synced).length;

  final DateTime day;
  final TodayStatus status;
  final List<Visit> visits;
  final int synced;
  int get total => visits.length;
  int get outstanding => total - synced;

  @override
  List<Object> get props => [day, status, visits];
}
