/// Colar e copiar imagens. Só existe no navegador; no APK as funções não fazem nada.
library;

export 'infra_image_clipboard_stub.dart' if (dart.library.js_interop) 'infra_image_clipboard_web.dart';
