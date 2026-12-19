import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../domain/entities/visit.dart';
import '../../domain/enums/sync_status.dart';
import '../outcome_label.dart';
import 'sync_status_badge.dart';
import 'photo_thumbnail.dart';

class VisitCard extends StatelessWidget {
  const VisitCard(this.visit, {required this.onRetry, super.key});
  final Visit visit;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) {
    final type = Theme.of(context).textTheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                PhotoThumbnail(
                  reference: visit.photoPath,
                  fallback: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppColors.primaryLight,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.storefront_outlined,
                      color: AppColors.primary,
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        visit.shopName,
                        style: type.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(visit.outcome.label, style: type.bodyMedium),
                    ],
                  ),
                ),
              ],
            ),
            if (visit.note.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(visit.note, maxLines: 3, overflow: TextOverflow.ellipsis),
            ],
            const Divider(height: 24, color: AppColors.border),
            SizedBox(
              width: double.infinity,
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  Text(
                    DateFormat.jm().format(visit.createdAt.toLocal()),
                    style: type.bodyMedium,
                  ),
                  SyncStatusBadge(visit.syncStatus),
                  if (visit.syncStatus == SyncStatus.failed)
                    TextButton.icon(
                      onPressed: onRetry,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Retry'),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
