import 'dart:typed_data';

Future<String?> saveFileImplementation({
  required Uint8List bytes,
  required String fileName,
}) async {
  throw UnsupportedError('Cannot save file without platform implementation.');
}
