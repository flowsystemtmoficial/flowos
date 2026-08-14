import 'package:flutter/foundation.dart';

String normalizeUrl(String? url) {
  if (url == null || url.isEmpty) return '';
  if (kIsWeb) {
    final host = Uri.base.host;
    if (host != 'localhost' && host != '127.0.0.1' && host.isNotEmpty) {
      if (url.startsWith('http://167.172.136.42:4000')) {
        return url.replaceFirst('http://167.172.136.42:4000', '');
      } else if (url.startsWith('https://167.172.136.42:4000')) {
        return url.replaceFirst('https://167.172.136.42:4000', '');
      } else if (url.startsWith('http://167.172.136.42')) {
        return url.replaceFirst('http://167.172.136.42', '');
      } else if (url.startsWith('https://167.172.136.42')) {
        return url.replaceFirst('https://167.172.136.42', '');
      } else if (url.startsWith('https://api.fgaos.com.br')) {
        return url.replaceFirst('https://api.fgaos.com.br', '');
      }
    } else {
      if (url.startsWith('/uploads/')) {
        return 'https://api.fgaos.com.br$url';
      }
      if (url.startsWith('http://167.172.136.42:4000')) {
        return url.replaceFirst('http://167.172.136.42:4000', 'https://api.fgaos.com.br');
      } else if (url.startsWith('https://167.172.136.42:4000')) {
        return url.replaceFirst('https://167.172.136.42:4000', 'https://api.fgaos.com.br');
      } else if (url.startsWith('http://167.172.136.42')) {
        return url.replaceFirst('http://167.172.136.42', 'https://api.fgaos.com.br');
      } else if (url.startsWith('https://167.172.136.42')) {
        return url.replaceFirst('https://167.172.136.42', 'https://api.fgaos.com.br');
      }
    }
  }
  return url;
}
