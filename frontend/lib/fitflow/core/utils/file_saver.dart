import 'dart:typed_data';

import 'file_saver_stub.dart'
    if (dart.library.io) 'file_saver_mobile.dart'
    if (dart.library.html) 'file_saver_web.dart';

abstract class FileSaver {
  static Future<String?> saveFile({
    required Uint8List bytes,
    required String fileName,
  }) async {
    return await saveFileImplementation(bytes: bytes, fileName: fileName);
  }
}
