// ignore: avoid_web_libraries_in_flutter
import 'dart:html' as html;

void downloadFile(String url, String filename) {
  final anchor = html.AnchorElement(href: url)
    ..target = 'blank'
    ..download = filename;
  
  html.document.body?.append(anchor);
  anchor.click();
  anchor.remove();
}
