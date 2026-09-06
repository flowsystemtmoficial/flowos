// ignore: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:async';
import 'dart:html' as html;
import 'dart:js_util' as js_util;
import 'dart:typed_data';

bool _isEditableTarget(html.EventTarget? target) {
  if (target == null) return false;
  if (target is html.InputElement || target is html.TextAreaElement) return true;
  if (target is html.Element) {
    final el = target;
    if (el.isContentEditable == true) return true;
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
  StreamSubscription<html.ClipboardEvent>? htmlSub;

  controller = StreamController<Uint8List>.broadcast(
    onListen: () {
      htmlSub = html.document.onPaste.listen((event) {
        if (_isEditableTarget(event.target)) return;
        final items = event.clipboardData?.items;
        if (items == null) return;

        final count = items.length ?? 0;
        for (var i = 0; i < count; i++) {
          final item = items[i];
          final type = item.type ?? '';
          if (!type.startsWith('image/')) continue;
          event.preventDefault();
          final blob = item.getAsFile();
          if (blob == null) continue;
          final reader = html.FileReader();
          reader.onLoadEnd.listen((_) {
            final result = reader.result;
            if (result is ByteBuffer) {
              controller.add(Uint8List.view(result));
            } else if (result is Uint8List) {
              controller.add(result);
            } else if (result is List<int>) {
              controller.add(Uint8List.fromList(result));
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
    final blob = html.Blob([bytes], mimeType);
    final clipboardItemCtor = js_util.getProperty(html.window, 'ClipboardItem');
    if (clipboardItemCtor == null) return false;
    final item = js_util.callConstructor(clipboardItemCtor, [
      js_util.jsify({mimeType: blob}),
    ]);
    final clipboard = js_util.getProperty(html.window.navigator, 'clipboard');
    if (clipboard == null) return false;
    await js_util.promiseToFuture(js_util.callMethod(clipboard, 'write', [
      [item],
    ]));
    return true;
  } catch (_) {
    return false;
  }
}

