import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';
import 'package:web/web.dart' as web;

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

/// Opens the browser's native image picker for PNG/JPG/WebP dish photos (<= 5 MB).
Future<PickedDishImage?> pickDishImageFile() async {
  final completer = Completer<PickedDishImage?>();
  final input = web.HTMLInputElement()
    ..type = 'file'
    ..accept = 'image/png,image/jpeg,image/webp';

  input.onchange = ((web.Event _) {
    final files = input.files;
    if (files == null || files.length == 0) {
      if (!completer.isCompleted) completer.complete(null);
      return;
    }
    final file = files.item(0);
    if (file == null) {
      if (!completer.isCompleted) completer.complete(null);
      return;
    }
    if (file.size > 5 * 1024 * 1024) {
      if (!completer.isCompleted) {
        completer.completeError(Exception('Image must be 5 MB or smaller.'));
      }
      return;
    }

    final reader = web.FileReader();
    reader.onloadend = ((web.Event _) {
      final result = reader.result;
      if (result == null) {
        if (!completer.isCompleted) completer.complete(null);
        return;
      }
      final buffer = (result as JSArrayBuffer).toDart;
      final bytes = buffer.asUint8List();
      final mime = file.type.isNotEmpty ? file.type : 'image/jpeg';
      if (!completer.isCompleted) {
        completer.complete(PickedDishImage(
          bytes: bytes,
          fileName: file.name,
          contentType: mime,
        ));
      }
    }).toJS;
    reader.readAsArrayBuffer(file);
  }).toJS;

  input.click();
  return completer.future;
}
