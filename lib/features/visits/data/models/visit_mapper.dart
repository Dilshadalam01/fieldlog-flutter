import '../../domain/entities/visit.dart';
import '../../domain/enums/sync_status.dart';
import '../../domain/enums/visit_outcome.dart';

abstract final class VisitMapper {
  static Map<String, Object?> encode(Visit visit) => {
    'id': visit.id,
    'shopName': visit.shopName,
    'outcome': visit.outcome.name,
    'note': visit.note,
    'photoPath': visit.photoPath,
    'createdAt': visit.createdAt.microsecondsSinceEpoch,
    'syncStatus': visit.syncStatus.name,
    'retryCount': visit.retryCount,
    'syncedAt': visit.syncedAt?.microsecondsSinceEpoch,
    'nextRetryAt': visit.nextRetryAt?.microsecondsSinceEpoch,
    'lastSyncError': visit.lastSyncError,
    'lastAttemptAt': visit.lastAttemptAt?.microsecondsSinceEpoch,
  };

  static Visit decode(Object key, Object? value) {
    if (value is! Map || key is! String || key.isEmpty || value['id'] != key) {
      throw FormatException('Invalid visit key: $key');
    }
    final name = value['shopName'];
    final retries = value['retryCount'] ?? 0;
    if (name is! String ||
        name.trim().isEmpty ||
        retries is! int ||
        retries < 0) {
      throw FormatException('Invalid visit: $key');
    }

    return Visit(
      id: key,
      photoPath: value['photoPath'] as String?,
      shopName: name,
      outcome: VisitOutcome.values.byName(value['outcome'] as String),
      note: value['note'] as String? ?? '',
      createdAt: _timestamp(value['createdAt']),
      syncStatus: SyncStatus.values.byName(
        value['syncStatus'] as String? ?? 'pending',
      ),
      retryCount: retries,
      lastAttemptAt: _optional(value['lastAttemptAt']),
      syncedAt: _optional(value['syncedAt']),
      nextRetryAt: _optional(value['nextRetryAt']),
      lastSyncError: value['lastSyncError'] as String?,
    );
  }

  static DateTime? _optional(Object? value) =>
      value == null ? null : _timestamp(value);

  static DateTime _timestamp(Object? value) =>
      DateTime.fromMicrosecondsSinceEpoch(value as int, isUtc: true);
}
