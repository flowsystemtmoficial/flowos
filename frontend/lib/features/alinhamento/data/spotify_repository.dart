import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/convex_client.dart';

class SpotifyStatus {
  final bool configured;
  final bool hasCustomCreds;
  final String clientId;
  final bool connected;
  final String? displayName;
  final String? avatarUrl;
  final String? product;
  final String redirectUri;

  const SpotifyStatus({
    this.configured = false,
    this.hasCustomCreds = false,
    this.clientId = '',
    this.connected = false,
    this.displayName,
    this.avatarUrl,
    this.product,
    this.redirectUri = 'https://api.fgaos.com.br/api/spotify/callback',
  });

  factory SpotifyStatus.fromJson(Map<String, dynamic> j) => SpotifyStatus(
    configured: j['configured'] == true,
    hasCustomCreds: j['hasCustomCreds'] == true,
    clientId: (j['clientId'] as String?) ?? '',
    connected: j['connected'] == true,
    displayName: j['displayName'] as String?,
    avatarUrl: j['avatarUrl'] as String?,
    product: j['product'] as String?,
    redirectUri: (j['redirectUri'] as String?) ?? 'https://api.fgaos.com.br/api/spotify/callback',
  );
}

class SpotifyPlayerState {
  final bool active;
  final bool playing;
  final int progressMs;
  final int durationMs;
  final String? deviceName;
  final int volumePercent;
  final String? trackName;
  final String? artist;
  final String? album;
  final String? imageUrl;
  final String? uri;

  const SpotifyPlayerState({
    this.active = false,
    this.playing = false,
    this.progressMs = 0,
    this.durationMs = 0,
    this.deviceName,
    this.volumePercent = 100,
    this.trackName,
    this.artist,
    this.album,
    this.imageUrl,
    this.uri,
  });

  factory SpotifyPlayerState.fromJson(Map<String, dynamic> j) {
    final dev = j['device'] is Map ? Map<String, dynamic>.from(j['device'] as Map) : null;
    final tr = j['track'] is Map ? Map<String, dynamic>.from(j['track'] as Map) : null;
    return SpotifyPlayerState(
      active: j['active'] == true,
      playing: j['playing'] == true,
      progressMs: (j['progressMs'] as num?)?.toInt() ?? 0,
      durationMs: (j['durationMs'] as num?)?.toInt() ?? 0,
      deviceName: dev?['name'] as String?,
      volumePercent: (dev?['volumePercent'] as num?)?.toInt() ?? 100,
      trackName: tr?['name'] as String?,
      artist: tr?['artist'] as String?,
      album: tr?['album'] as String?,
      imageUrl: tr?['imageUrl'] as String?,
      uri: tr?['uri'] as String?,
    );
  }
}

class SpotifyPlaylist {
  final String id;
  final String name;
  final String? imageUrl;
  final int tracksTotal;
  final String uri;

  const SpotifyPlaylist({required this.id, required this.name, this.imageUrl, this.tracksTotal = 0, required this.uri});

  factory SpotifyPlaylist.fromJson(Map<String, dynamic> j) => SpotifyPlaylist(
    id: (j['id'] as String?) ?? '',
    name: (j['name'] as String?) ?? '',
    imageUrl: j['imageUrl'] as String?,
    tracksTotal: (j['tracksTotal'] as num?)?.toInt() ?? 0,
    uri: (j['uri'] as String?) ?? '',
  );
}

class SpotifyPodcast {
  final String id;
  final String name;
  final String publisher;
  final String? imageUrl;
  final int totalEpisodes;
  final String uri;

  const SpotifyPodcast({
    required this.id,
    required this.name,
    this.publisher = '',
    this.imageUrl,
    this.totalEpisodes = 0,
    required this.uri,
  });

  factory SpotifyPodcast.fromJson(Map<String, dynamic> j) => SpotifyPodcast(
    id: (j['id'] as String?) ?? '',
    name: (j['name'] as String?) ?? '',
    publisher: (j['publisher'] as String?) ?? '',
    imageUrl: j['imageUrl'] as String?,
    totalEpisodes: (j['totalEpisodes'] as num?)?.toInt() ?? 0,
    uri: (j['uri'] as String?) ?? '',
  );
}

class SpotifyEpisode {
  final String id;
  final String name;
  final String releaseDate;
  final int durationMs;
  final String? imageUrl;
  final String uri;

  const SpotifyEpisode({
    required this.id,
    required this.name,
    this.releaseDate = '',
    this.durationMs = 0,
    this.imageUrl,
    required this.uri,
  });

  factory SpotifyEpisode.fromJson(Map<String, dynamic> j) => SpotifyEpisode(
    id: (j['id'] as String?) ?? '',
    name: (j['name'] as String?) ?? '',
    releaseDate: (j['releaseDate'] as String?) ?? '',
    durationMs: (j['durationMs'] as num?)?.toInt() ?? 0,
    imageUrl: j['imageUrl'] as String?,
    uri: (j['uri'] as String?) ?? '',
  );
}

class SpotifyRepository {
  final ConvexClient _client;
  SpotifyRepository(this._client);

  Future<SpotifyStatus> status() async {
    try {
      return SpotifyStatus.fromJson(Map<String, dynamic>.from(await _client.query('spotify:status', {}) as Map));
    } catch (_) {
      return const SpotifyStatus();
    }
  }

  Future<String> authUrl() async =>
      ((await _client.query('spotify:authUrl', {}) as Map)['url'] as String?) ?? '';

  Future<void> salvarCredenciais(String clientId, String clientSecret) =>
      _client.mutation('spotify:salvarCredenciais', {'clientId': clientId, 'clientSecret': clientSecret});

  Future<void> desconectar() => _client.mutation('spotify:desconectar', {});

  Future<SpotifyPlayerState> playerState() async =>
      SpotifyPlayerState.fromJson(Map<String, dynamic>.from(await _client.query('spotify:playerState', {}) as Map));

  Future<List<SpotifyPlaylist>> playlists() async {
    final r = await _client.query('spotify:playlists', {});
    return r is List ? r.map((e) => SpotifyPlaylist.fromJson(Map<String, dynamic>.from(e as Map))).toList() : const [];
  }

  Future<List<SpotifyPodcast>> podcasts() async {
    final r = await _client.query('spotify:podcasts', {});
    return r is List ? r.map((e) => SpotifyPodcast.fromJson(Map<String, dynamic>.from(e as Map))).toList() : const [];
  }

  Future<List<SpotifyEpisode>> podcastEpisodios(String showId) async {
    final r = await _client.query('spotify:podcastEpisodios', {'showId': showId});
    return r is List ? r.map((e) => SpotifyEpisode.fromJson(Map<String, dynamic>.from(e as Map))).toList() : const [];
  }

  Future<void> comando(String action, {String? uri, int? volumePercent}) =>
      _client.mutation('spotify:comando', {'action': action, 'uri': ?uri, 'volumePercent': ?volumePercent});
}

final spotifyRepositoryProvider = Provider<SpotifyRepository>((ref) {
  return SpotifyRepository(ref.watch(convexClientProvider));
});

final spotifyStatusProvider = FutureProvider.autoDispose<SpotifyStatus>((ref) {
  return ref.watch(spotifyRepositoryProvider).status();
});

final spotifyPlayerProvider = FutureProvider.autoDispose<SpotifyPlayerState>((ref) {
  return ref.watch(spotifyRepositoryProvider).playerState();
});

final spotifyPlaylistsProvider = FutureProvider.autoDispose<List<SpotifyPlaylist>>((ref) {
  return ref.watch(spotifyRepositoryProvider).playlists();
});

final spotifyPodcastsProvider = FutureProvider.autoDispose<List<SpotifyPodcast>>((ref) {
  return ref.watch(spotifyRepositoryProvider).podcasts();
});

final spotifyPodcastEpisodiosProvider = FutureProvider.autoDispose.family<List<SpotifyEpisode>, String>((ref, showId) {
  return ref.watch(spotifyRepositoryProvider).podcastEpisodios(showId);
});
