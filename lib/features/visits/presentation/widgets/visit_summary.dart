import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';

class VisitSummary extends StatelessWidget {
  const VisitSummary({
    super.key,
    required this.total,
    required this.synced,
    required this.outstanding,
  });
  final int total, synced, outstanding;

  @override
  Widget build(BuildContext context) {
    final type = Theme.of(context).textTheme;
    final items = [
      ('Total', total, Icons.assignment_outlined, AppColors.primary),
      ('Synced', synced, Icons.check_circle_outline, AppColors.success),
      ('Outstanding', outstanding, Icons.schedule, AppColors.warning),
    ];
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
        child: LayoutBuilder(
          builder: (context, box) {
            final compact =
                box.maxWidth < MediaQuery.textScalerOf(context).scale(12) * 24;
            return Column(
              children: [
                if (compact)
                  for (final (label, count, icon, color) in items)
                    Row(
                      children: [
                        Icon(icon, size: 20, color: color),
                        const SizedBox(width: 8),
                        Expanded(child: Text(label)),
                        Text('$count', style: type.titleLarge),
                      ],
                    )
                else
                  Row(
                    children: [
                      for (final (label, count, icon, color) in items)
                        Expanded(
                          child: Column(
                            children: [
                              Wrap(
                                spacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Icon(icon, color: color, size: 18),
                                  Text('$count', style: type.titleLarge),
                                ],
                              ),
                              Text(label, style: type.labelMedium),
                            ],
                          ),
                        ),
                    ],
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}
