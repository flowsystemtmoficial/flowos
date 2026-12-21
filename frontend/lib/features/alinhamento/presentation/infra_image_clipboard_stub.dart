import 'dart:typed_data';

const bool kImageClipboardSupported = false;

/// Avisa quando o usuário cola imagens (Ctrl+V). Devolve a função que para de escutar.
void Function() listenPastedImages(void Function(List<(Uint8List, String)> images) onImages) => () {};

Future<void> copyPngToClipboard(Uint8List png) async =>
    throw UnsupportedError('Copiar imagem só funciona no navegador.');
