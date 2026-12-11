// ignore: avoid_web_libraries_in_flutter
import 'dart:html' as html;

Future<void> downloadFileUniversal(String url, String filename) async {
  final anchor = html.AnchorElement(href: url)
    ..target = '_blank'
    ..download = filename;
  html.document.body?.children.add(anchor);
  anchor.click();
  anchor.remove();
}

