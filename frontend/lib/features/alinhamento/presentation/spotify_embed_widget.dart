export 'spotify_embed_stub.dart' if (dart.library.html) 'spotify_embed_web.dart';

/// Converte qualquer link `open.spotify.com/...` em URL de embed.
String? spotifyEmbedUrlFromLink(String? rawUrl) {
  final s = (rawUrl ?? '').trim();
  if (s.isEmpty) return null;
  final m = RegExp(r'open\.spotify\.com/(?:intl-[a-z-]+/)?(track|album|playlist|episode|show)/([A-Za-z0-9]+)').firstMatch(s);
  if (m == null) return null;
  return 'https://open.spotify.com/embed/${m.group(1)}/${m.group(2)}?utm_source=generator&theme=0';
}
