import 'package:material_ui/material_ui.dart';

import 'core/theme/app_theme.dart';
import 'features/visits/presentation/pages/today_page.dart';

class FieldLogApp extends StatelessWidget {
  const FieldLogApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'FieldLog',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: const TodayPage(),
    );
  }
}
