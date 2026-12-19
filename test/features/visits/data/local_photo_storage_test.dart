import 'dart:convert';
import 'dart:io';

import 'package:fieldlog/features/visits/data/services/local_photo_storage.dart';
import 'package:fieldlog/features/visits/data/datasources/visit_local_source.dart';
import 'package:fieldlog/features/visits/data/repositories/local_visit_repository.dart';
import 'package:fieldlog/features/visits/domain/enums/visit_outcome.dart';
import 'package:fieldlog/features/visits/presentation/cubits/log_visit/log_visit_cubit.dart';
import 'package:hive/hive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory root;
  late File source;
  late LocalPhotoStorage storage;
  setUp(() async {
    root = await Directory.systemTemp.createTemp('fieldlog_photo_');
    addTearDown(() => root.delete(recursive: true));
    storage = LocalPhotoStorage(directory: () async => root);
    source = File(p.join(root.path, 'camera.PNG'));
    await source.writeAsBytes(
      base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
      ),
    );
  });
  test('a fresh storage instance resolves the permanent copy without the camera cache', () async {
    final bytes = await source.readAsBytes();
    final path = await storage.store(source.path, 'visit-1');
    expect(path, p.join('visit_photos', 'visit-1.png'));
    expect(p.isRelative(path), isTrue);
    await source.delete();
    final reopened = LocalPhotoStorage(directory: () async => root);
    final file = File((await reopened.resolve(path))!);
    expect(await file.readAsBytes(), bytes);
    await file.delete();
    expect(await reopened.resolve(path), isNull);
  });
  test('missing sources, collisions and unsafe references never overwrite existing files', () async {
    final ref = await storage.store(source.path, 'one');
    final target = File((await storage.resolve(ref))!);
    final before = await target.readAsBytes();
    await source.writeAsString('different');
    await expectLater(
      storage.store(source.path, 'one'),
      throwsA(isA<FileSystemException>()),
    );
    await expectLater(
      storage.discardUncommitted('visit_photos/../camera.PNG'),
      throwsFormatException,
    );
    expect(await source.exists(), isTrue);
    await source.delete();
    await expectLater(storage.store(source.path, 'two'), throwsStateError);
    expect(await target.readAsBytes(), before);
  });

  test(
    'visit saved through Cubit reopens from Hive after camera cache removal',
    () async {
      Hive.init(root.path);
      addTearDown(Hive.close);
      Future<LocalVisitRepository> open() async => LocalVisitRepository(
        VisitLocalSource(
          await Hive.openBox<dynamic>('visits', crashRecovery: false),
        ),
      );
      final repo = await open();
      var saved = false;
      final cubit = LogVisitCubit(
        repo,
        () {
          saved = true;
        },
        camera: () async => source.path,
        photos: storage,
        now: () => DateTime.utc(2026),
      );
      addTearDown(cubit.close);
      final bytes = await source.readAsBytes();
      await cubit.capturePhoto();
      await cubit.submit('Market', VisitOutcome.orderPlaced, 'Offline');
      expect(saved, isTrue);
      await source.delete();
      await Hive.close();
      final reopened = await open();
      final visit = (await reopened.watchVisits().first).single;
      expect(visit.photoPath, p.join('visit_photos', '${visit.id}.png'));
      final photos = LocalPhotoStorage(directory: () async => root);
      final file = File((await photos.resolve(visit.photoPath!))!);
      expect(await file.readAsBytes(), bytes);
    },
  );
}
