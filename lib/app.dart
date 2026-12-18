import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import 'core/theme/app_theme.dart';
import 'features/visits/domain/repositories/visit_repository.dart';
import 'features/visits/domain/services/visit_remote.dart';
import 'features/visits/presentation/cubits/today/today_cubit.dart';
import 'features/visits/presentation/pages/today_page.dart';

class FieldLogApp extends StatelessWidget {
  const FieldLogApp({
    super.key,
    this.now = DateTime.now,
    required this.remote,
    required this.repository,
  });
  final DateTime Function() now;
  final VisitRemote remote;
  final VisitRepository repository;
  @override
  Widget build(BuildContext context) => RepositoryProvider.value(
    value: repository,
    child: MaterialApp(
      title: 'FieldLog',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: BlocProvider(
        create: (_) => TodayCubit(repository, remote, now: now),
        child: const TodayPage(),
      ),
    ),
  );
}
