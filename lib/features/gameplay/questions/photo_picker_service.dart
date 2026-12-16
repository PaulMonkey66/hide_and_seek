import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';

/// Source for capturing or selecting compressed JPEG photos.
enum PhotoPickSource { camera, gallery }

/// In-memory compressed image payload ready for Firebase Storage upload.
class PickedPhotoBytes {
  const PickedPhotoBytes({
    required this.bytes,
    required this.fileName,
  });

  final Uint8List bytes;
  final String fileName;
}

/// Abstract service wrapping camera/gallery photo capture & client-side resize.
abstract class PhotoPickerService {
  Future<PickedPhotoBytes?> pickCompressedPhoto(PhotoPickSource source);
}

/// Production implementation backed by `image_picker` (max 1440px, JPEG q=78).
class DevicePhotoPickerService implements PhotoPickerService {
  DevicePhotoPickerService({ImagePicker? picker}) : _picker = picker;

  final ImagePicker? _picker;

  @override
  Future<PickedPhotoBytes?> pickCompressedPhoto(PhotoPickSource source) async {
    final picker = _picker ?? ImagePicker();
    final xFile = await picker.pickImage(
      source: source == PhotoPickSource.camera
          ? ImageSource.camera
          : ImageSource.gallery,
      maxWidth: 1440,
      maxHeight: 1440,
      imageQuality: 78,
    );
    if (xFile == null) return null;
    final bytes = await xFile.readAsBytes();
    return PickedPhotoBytes(bytes: bytes, fileName: xFile.name);
  }
}
