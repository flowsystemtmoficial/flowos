import 'package:flutter/foundation.dart';

String normalizeUrl(String? url) {
  if (url == null || url.isEmpty) return '';
  if (kIsWeb) {
    if (url.startsWith('http://167.172.136.42:4000')) {
      return url.replaceFirst('http://167.172.136.42:4000', '');
    } else if (url.startsWith('https://167.172.136.42:4000')) {
      return url.replaceFirst('https://167.172.136.42:4000', '');
    } else if (url.startsWith('http://167.172.136.42')) {
      return url.replaceFirst('http://167.172.136.42', '');
    } else if (url.startsWith('https://167.172.136.42')) {
      return url.replaceFirst('https://167.172.136.42', '');
    }
  }
  return url;
}
