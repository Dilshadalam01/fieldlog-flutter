import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../domain/repositories/photo_storage.dart';
import '../../domain/repositories/visit_repository.dart';
import '../cubits/log_visit/log_visit_cubit.dart';
import '../cubits/today/today_cubit.dart';
import '../cubits/today/today_state.dart';
import '../widgets/empty_visits_view.dart';
import '../widgets/visit_card.dart';
import '../widgets/visit_summary.dart';
import 'log_visit_page.dart';

class TodayPage extends StatefulWidget {
  const TodayPage({
    super.key,
    required this.camera,
    required this.interruptedCapture,
  });
  final CapturePhoto camera;
  final bool interruptedCapture;
  @override
  State<TodayPage> createState() => _TodayPageState();
}

class _TodayPageState extends State<TodayPage> {
  late final AppLifecycleListener _listener;
  @override
  void initState() {
    super.initState();
    if (widget.interruptedCapture) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Camera capture was interrupted. Please reopen the form and retake the photo.',
              ),
            ),
          );
        }
      });
    }
    _listener = AppLifecycleListener(
      onResume: context.read<TodayCubit>().resume,
      onHide: context.read<TodayCubit>().pause,
    );
  }

  @override
  void dispose() {
    _listener.dispose();
    super.dispose();
  }

  Future<void> _log() async {
    final today = context.read<TodayCubit>();
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (context) => BlocProvider(
          create: (context) => LogVisitCubit(
            context.read<VisitRepository>(),
            today.sync,
            camera: widget.camera,
            photos: context.read<PhotoStorage>(),
            now: today.currentTime,
          ),
          child: const LogVisitPage(),
        ),
      ),
    );
    if (mounted && saved == true) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Visit saved'),
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final type = Theme.of(context).textTheme;
    final showAction = context.select(
      (TodayCubit cubit) => cubit.state.total > 0,
    );
    return Scaffold(
      floatingActionButton: showAction
          ? FloatingActionButton.extended(
              onPressed: _log,
              backgroundColor: AppColors.primary,
              foregroundColor: AppColors.surface,
              elevation: 1,
              icon: const Icon(Icons.add),
              label: const Text('Log visit'),
            )
          : null,
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            _header(type),
            BlocBuilder<TodayCubit, TodayState>(
              builder: (context, state) => _content(state),
            ),
          ],
        ),
      ),
    );
  }

  Widget _header(TextTheme type) => SliverPadding(
    padding: const EdgeInsets.fromLTRB(16, 24, 16, 16),
    sliver: SliverToBoxAdapter(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'FieldLog',
            style: type.titleMedium?.copyWith(
              color: AppColors.primary,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 16),
          Semantics(
            header: true,
            child: Text(
              "Today's visits",
              style: type.headlineMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(height: 4),
          BlocSelector<TodayCubit, TodayState, DateTime>(
            selector: (s) => s.day,
            builder: (_, day) =>
                Text(DateFormat('EEEE, MMMM d, y').format(day)),
          ),
        ],
      ),
    ),
  );
  Widget _content(TodayState state) => switch (state.status) {
    TodayStatus.loading => const SliverToBoxAdapter(
      child: Center(child: CircularProgressIndicator()),
    ),
    TodayStatus.failure => SliverToBoxAdapter(
      child: Column(
        children: [
          const Text(
            'Could not load local visits.',
            textAlign: TextAlign.center,
          ),
          TextButton(
            onPressed: context.read<TodayCubit>().reload,
            child: const Text('Reload'),
          ),
        ],
      ),
    ),
    TodayStatus.ready => SliverPadding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 112),
      sliver: SliverList.builder(
        itemCount: state.total == 0 ? 2 : state.total + 1,
        itemBuilder: (context, index) {
          if (index == 0) {
            return Column(
              children: [
                if (state.storageError)
                  TextButton.icon(
                    onPressed: context.read<TodayCubit>().reload,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Sync storage error. Reload visits'),
                  ),
                VisitSummary(
                  total: state.total,
                  synced: state.synced,
                  outstanding: state.outstanding,
                ),
                if (state.olderFailures > 0)
                  TextButton.icon(
                    onPressed: context.read<TodayCubit>().retryOlder,
                    icon: const Icon(Icons.refresh),
                    label: Text(
                      'Retry earlier visits (${state.olderFailures})',
                    ),
                  ),
                if (state.failedIds.length > 1)
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: context.read<TodayCubit>().retryAll,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Retry all'),
                    ),
                  ),
              ],
            );
          }
          if (state.total == 0) return EmptyVisitsView(onLog: _log);
          final visit = state.visits[index - 1];
          return Padding(
            key: ValueKey(visit.id),
            padding: const EdgeInsets.only(top: 16),
            child: VisitCard(
              visit,
              onRetry: () => context.read<TodayCubit>().retry(visit.id),
            ),
          );
        },
      ),
    ),
  };
}
