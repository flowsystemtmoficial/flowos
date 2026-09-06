import 'dart:async';
import 'dart:typed_data';

/// Non-web: paste-image stream is a no-op; use image picker instead.
StreamSubscription<Uint8List>? listenClipboardImages(
  void Function(Uint8List bytes) onImage,
) {
  return null;
}

Future<bool> copyImageBytesToClipboard(Uint8List bytes, {String mimeType = 'image/png'}) async {
  return false;
}
