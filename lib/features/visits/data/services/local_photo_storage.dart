import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../domain/repositories/photo_storage.dart';

class LocalPhotoStorage implements PhotoStorage {
  LocalPhotoStorage({this.directory = getApplicationSupportDirectory});
  final Future<Directory> Function() directory;
  static const _folder = 'visit_photos';
  Directory? _root;

  Future<File> _file(String reference) async {
    if (p.dirname(reference) != _folder ||
        !RegExp(r'^[a-zA-Z0-9_-]+\.[a-zA-Z0-9]+$')
            .hasMatch(p.basename(reference))) {
      throw const FormatException('Invalid photo reference');
    }
    final root = _root ??= await directory();
    return File(p.join(root.path, reference));
  }

  @override
  Future<String> store(String sourcePath, String visitId) async {
    final source = File(sourcePath);
    if (!await source.exists() || await source.length() == 0) {
      throw StateError('Missing photo');
    }
    final reference = p.join(
      _folder,
      '$visitId${p.extension(sourcePath).toLowerCase()}',
    );
    final target = await _file(reference);
    await target.parent.create(recursive: true);
    await target.create(exclusive: true);
    try {
      await source.openRead().pipe(target.openWrite());
      return reference;
    } catch (_) {
      await target.delete();
      rethrow;
    }
  }

  @override
  Future<String?> resolve(String reference) async {
    final file = await _file(reference);
    return await file.exists() ? file.path : null;
  }

  @override
  Future<void> discardUncommitted(String reference) async {
    final file = await _file(reference);
    if (await file.exists()) await file.delete();
  }
}
