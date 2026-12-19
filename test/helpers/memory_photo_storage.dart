import 'package:fieldlog/features/visits/domain/repositories/photo_storage.dart';

class MemoryPhotoStorage implements PhotoStorage {
  final files = <String, String>{};
  bool fail = false;
  @override
  Future<String> store(String sourcePath, String visitId) async {
    if (fail) throw StateError('Storage unavailable');
    final reference = 'visit_photos/$visitId.jpg';
    files[reference] = sourcePath;
    return reference;
  }

  @override
  Future<String?> resolve(String reference) async => files[reference];
  @override
  Future<void> discardUncommitted(String reference) async {
    files.remove(reference);
  }
}
