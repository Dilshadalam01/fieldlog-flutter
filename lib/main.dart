import 'package:flutter/widgets.dart';

import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'core/theme/app_theme.dart';
import 'features/visits/data/datasources/visit_local_source.dart';
import 'features/visits/data/repositories/local_visit_repository.dart';

void main() => runApp(const FieldLogApp());
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    final source = await VisitLocalSource.open();
    runApp(FieldLogApp(repository: LocalVisitRepository(source)));
  } catch (error, stack) {
    FlutterError.reportError(
      FlutterErrorDetails(exception: error, stack: stack),
    );
    runApp(
      MaterialApp(
        theme: AppTheme.light,
        debugShowCheckedModeBanner: false,
        home: Scaffold(
          body: SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  'Could not open local visits. Check device storage and reopen FieldLog.',
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
