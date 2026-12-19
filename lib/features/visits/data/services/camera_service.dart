import 'dart:io';

import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../domain/repositories/photo_storage.dart';

class CameraService {
  final _picker = ImagePicker();

  Future<String?> capture() async {
    try {
      final photo = await _picker.pickImage(
        source: ImageSource.camera,
        preferredCameraDevice: CameraDevice.rear,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 80,
        requestFullMetadata: false,
      );
      return photo?.path;
    } on PlatformException catch (error) {
      if ({
        'camera_access_denied',
        'camera_access_restricted',
        'no_available_camera',
        'no_activity',
        'invalid_source',
      }.contains(error.code)) {
        throw const CameraUnavailable();
      }
      rethrow;
    }
  }

  // An interrupted capture has no persisted draft ID to associate it with.
  Future<bool> interruptedCapture() async {
    if (!Platform.isAndroid) return false;
    try {
      final result = await _picker.retrieveLostData();
      return !result.isEmpty;
    } on Exception {
      return true;
    }
  }
}
