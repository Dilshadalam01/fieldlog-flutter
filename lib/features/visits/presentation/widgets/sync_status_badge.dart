import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../domain/enums/sync_status.dart';

class SyncStatusBadge extends StatelessWidget {
  const SyncStatusBadge(this.status, {super.key});
  final SyncStatus status;

  @override
  Widget build(BuildContext context) {
    final (text, icon, color) = switch (status) {
      SyncStatus.syncing => ('Syncing', null, AppColors.syncing),
      SyncStatus.pending => ('Pending', Icons.schedule, AppColors.warning),
      SyncStatus.synced => (
        'Synced',
        Icons.check_circle_outline,
        AppColors.success,
      ),
      SyncStatus.failed => ('Failed', Icons.error_outline, AppColors.error),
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
            if (icon == null)
              SizedBox.square(
                dimension: 16,
                child: CircularProgressIndicator(strokeWidth: 2, color: color),
              )
            else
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
