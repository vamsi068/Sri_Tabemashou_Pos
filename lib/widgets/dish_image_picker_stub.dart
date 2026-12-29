import 'dart:typed_data';

class PickedDishImage {
  const PickedDishImage({
    required this.bytes,
    required this.fileName,
    required this.contentType,
  });

  final Uint8List bytes;
  final String fileName;
  final String contentType;
}

/// Non-web / VM test stub for dish image file picking.
Future<PickedDishImage?> pickDishImageFile() async => null;
