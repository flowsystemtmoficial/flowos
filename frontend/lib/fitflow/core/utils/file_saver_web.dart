import 'dart:convert';
// ignore: avoid_web_libraries_in_flutter
import 'dart:html' as html;
import 'dart:typed_data';

Future<String?> saveFileImplementation({
  required Uint8List bytes,
  required String fileName,
}) async {
  final base64String = base64Encode(bytes);
  final dataUrl = 'data:application/octet-stream;base64,$base64String';

  final anchor = html.AnchorElement(href: dataUrl)
    ..setAttribute('download', fileName)
    ..click();
    
  return 'Navegador (Download iniciado)';
}
