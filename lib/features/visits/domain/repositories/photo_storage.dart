typedef CapturePhoto = Future<String?> Function();

class CameraUnavailable implements Exception {
  const CameraUnavailable();
}

abstract interface class PhotoStorage {
  Future<String> store(String sourcePath, String visitId);
  Future<String?> resolve(String reference);
  Future<void> discardUncommitted(String reference);
}
