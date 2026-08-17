import 'dart:io';
import 'dart:typed_data';
import 'package:path_provider/path_provider.dart';

Future<String?> saveFileImplementation({
  required Uint8List bytes,
  required String fileName,
}) async {
  final dir = await getDownloadsDirectory() ?? await getApplicationDocumentsDirectory();
  final filePath = '${dir.path}/$fileName';
  final file = File(filePath);
  await file.writeAsBytes(bytes);
  return filePath;
}
