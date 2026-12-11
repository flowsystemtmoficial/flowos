import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';
import 'package:web/web.dart' as web;

bool _isEditableTarget(web.EventTarget? target) {
  if (target == null) return false;
  if (target.isA<web.HTMLInputElement>() || target.isA<web.HTMLTextAreaElement>()) return true;
  if (target.isA<web.HTMLElement>()) {
    final el = target as web.HTMLElement;
    if (el.isContentEditable) return true;
    final tag = el.tagName.toLowerCase();
    if (tag == 'input' || tag == 'textarea') return true;
  }
  return false;
}

/// Web: captures image paste (Ctrl+V / Cmd+V) when focus is not in a text field.
StreamSubscription<Uint8List>? listenClipboardImages(
  void Function(Uint8List bytes) onImage,
) {
  late final StreamController<Uint8List> controller;
  // ignore: cancel_subscriptions
  StreamSubscription<web.ClipboardEvent>? htmlSub;

  controller = StreamController<Uint8List>.broadcast(
    onListen: () {
      htmlSub = web.EventStreamProviders.pasteEvent.forTarget(web.document).listen((event) {
        if (_isEditableTarget(event.target)) return;
        final items = event.clipboardData?.items;
        if (items == null) return;

        final count = items.length;
        for (var i = 0; i < count; i++) {
          final item = items[i];
          final type = item.type;
          if (!type.startsWith('image/')) continue;
          event.preventDefault();
          final blob = item.getAsFile();
          if (blob == null) continue;
          final reader = web.FileReader();
          reader.onLoadEnd.listen((_) {
            final result = reader.result;
            if (result != null && result.isA<JSArrayBuffer>()) {
              final buf = result as JSArrayBuffer;
              controller.add(buf.toDart.asUint8List());
            }
          });
          reader.readAsArrayBuffer(blob);
          break;
        }
      });
    },
    onCancel: () {
      htmlSub?.cancel();
      htmlSub = null;
    },
  );

  return controller.stream.listen(onImage);
}

Future<bool> copyImageBytesToClipboard(Uint8List bytes, {String mimeType = 'image/png'}) async {
  try {
    final blob = web.Blob([bytes.toJS].toJS, web.BlobPropertyBag(type: mimeType));
    final item = web.ClipboardItem({mimeType: blob}.jsify() as JSObject);
    await web.window.navigator.clipboard.write([item].toJS).toDart;
    return true;
  } catch (_) {
    return false;
  }
}
