import 'package:flutter/foundation.dart';

const _apiPublicBase = 'https://api.fgaos.com.br';

/// Normaliza URLs de mídia para uso seguro no Flutter Web (HTTPS / Vercel).
String normalizeUrl(String? url) {
  if (url == null || url.isEmpty) return '';

  var value = url.trim();

  // Caminhos locais de dispositivo móvel não podem ser carregados na Web/admin
  if (value.startsWith('/data/') ||
      value.startsWith('/storage/') ||
      value.startsWith('/var/') ||
      value.startsWith('file://')) {
    return '';
  }

  // Relative uploads → API pública
  if (value.startsWith('/uploads/')) {
    return '$_apiPublicBase$value';
  }
  if (value.startsWith('uploads/')) {
    return '$_apiPublicBase/$value';
  }

  // IP da VPS (http/https, com ou sem porta) → api.fgaos.com.br HTTPS
  value = value
      .replaceFirst('http://167.172.136.42:4000', _apiPublicBase)
      .replaceFirst('https://167.172.136.42:4000', _apiPublicBase)
      .replaceFirst('http://167.172.136.42', _apiPublicBase)
      .replaceFirst('https://167.172.136.42', _apiPublicBase);

  // HTTP acidental na API → HTTPS (evita Mixed Content)
  if (value.startsWith('http://api.fgaos.com.br')) {
    value = value.replaceFirst('http://api.fgaos.com.br', _apiPublicBase);
  }

  // Em web HTTPS, qualquer http:// restante quebra Mixed Content
  if (kIsWeb && value.startsWith('http://')) {
    value = value.replaceFirst('http://', 'https://');
  }

  return value;
}
