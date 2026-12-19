import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'core/theme/app_theme.dart';
import 'features/visits/data/datasources/fake_visit_remote.dart';
import 'features/visits/data/datasources/visit_local_source.dart';
import 'features/visits/data/repositories/local_visit_repository.dart';
import 'features/visits/data/services/camera_service.dart';
import 'features/visits/data/services/local_photo_storage.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    final source = await VisitLocalSource.open();
    final camera = CameraService();
    runApp(
      FieldLogApp(
        camera: camera.capture,
        photos: LocalPhotoStorage(),
        interruptedCapture: await camera.interruptedCapture(),
        remote: FakeVisitRemote(),
        repository: LocalVisitRepository(source),
      ),
    );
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
