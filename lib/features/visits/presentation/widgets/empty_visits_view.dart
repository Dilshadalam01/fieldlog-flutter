import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';

class EmptyVisitsView extends StatelessWidget {
  const EmptyVisitsView({super.key, required this.onLog});
  final VoidCallback onLog;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 48),
    child: Column(
      children: [
        const CircleAvatar(
          radius: 36,
          backgroundColor: AppColors.primaryLight,
          child: Icon(
            Icons.storefront_outlined,
            size: 32,
            color: AppColors.primary,
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'No visits yet',
          style: Theme.of(context).textTheme.titleLarge,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 8),
        const Text(
          'Log your first shop visit to get started.',
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 24),
        FilledButton.icon(
          onPressed: onLog,
          icon: const Icon(Icons.add),
          label: const Text('Log visit'),
        ),
      ],
    ),
  );
}
