import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

const bool kImageClipboardSupported = true;

/// Avisa quando o usuário cola imagens (Ctrl+V). Devolve a função que para de escutar.
void Function() listenPastedImages(void Function(List<(Uint8List, String)> images) onImages) {
  final listener = ((web.ClipboardEvent event) {
    final items = event.clipboardData?.items;
    if (items == null) return;
    // Os arquivos precisam ser tirados do evento antes de qualquer espera.
    final files = <web.File>[];
    for (var i = 0; i < items.length; i++) {
      final item = items[i];
      if (item.kind != 'file' || !item.type.startsWith('image/')) continue;
      final file = item.getAsFile();
      if (file != null) files.add(file);
    }
    if (files.isEmpty) return;
    event.preventDefault();
    () async {
      onImages([
        for (final f in files) ((await f.arrayBuffer().toDart).toDart.asUint8List(), f.type),
      ]);
    }();
  }).toJS;
  web.document.addEventListener('paste', listener);
  return () => web.document.removeEventListener('paste', listener);
}

Future<void> copyPngToClipboard(Uint8List png) async {
  final blob = web.Blob([png.toJS].toJS, web.BlobPropertyBag(type: 'image/png'));
  final data = JSObject()..setProperty('image/png'.toJS, blob);
  await web.window.navigator.clipboard.write([web.ClipboardItem(data)].toJS).toDart;
}
