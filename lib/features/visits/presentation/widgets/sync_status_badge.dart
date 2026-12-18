import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../domain/enums/sync_status.dart';

class SyncStatusBadge extends StatelessWidget {
  const SyncStatusBadge(this.status, {super.key});
  final SyncStatus status;

  @override
  Widget build(BuildContext context) {
    final (text, icon, color) = switch (status) {
      SyncStatus.pending => ('Pending', Icons.schedule, AppColors.warning),
      SyncStatus.synced => (
        'Synced',
        Icons.check_circle_outline,
        AppColors.success,
      ),
      SyncStatus.failed => (
        'Retry needed',
        Icons.warning_amber_rounded,
        AppColors.error,
      ),
    };
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: color),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                text,
                style: Theme.of(context).textTheme.labelMedium
                    ?.copyWith(color: color),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
