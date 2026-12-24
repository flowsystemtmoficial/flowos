import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/spotify_repository.dart';
import 'alinhamento_theme.dart';
import 'spotify_embed_widget.dart';
import 'package:flow_os/core/widgets/flow_error_view.dart';

const _spGreen = Color(0xFF1DB954);
const _kPrefsKey = 'triforce_spotify_saved_links';

OverlayEntry? _spotifyOverlayEntry;
final ValueNotifier<bool> _spotifyVisible = ValueNotifier<bool>(false);
final GlobalKey _spotifyDialogKey = GlobalKey();

void abrirSpotifyPlayer(BuildContext context) {
  if (_spotifyOverlayEntry == null) {
    final overlay = Overlay.of(context, rootOverlay: true);
    _spotifyOverlayEntry = OverlayEntry(
      builder: (_) => const _PersistentSpotifyOverlay(),
    );
    overlay.insert(_spotifyOverlayEntry!);
  }
  _spotifyVisible.value = true;
}

void fecharSpotifyPlayer() {
  _spotifyVisible.value = false;
}

class _PersistentSpotifyOverlay extends StatelessWidget {
  const _PersistentSpotifyOverlay();

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final isWide = size.width >= 760;
    return ValueListenableBuilder<bool>(
      valueListenable: _spotifyVisible,
      builder: (context, visible, _) {
        final w = visible ? (size.width - 40).clamp(300.0, 580.0) : (isWide ? 360.0 : (size.width - 24).clamp(260.0, 340.0));
        final h = visible ? (size.height - 40).clamp(380.0, 700.0) : 82.0;
        final left = visible
            ? (size.width - w) / 2
            : (isWide ? (size.width - w - 250.0).clamp(240.0, size.width - w - 12.0) : (size.width - w) / 2);
        final top = visible ? (size.height - h) / 2 : 4.0;

        return Positioned.fill(
          child: Stack(
            children: [
              Positioned.fill(
                child: IgnorePointer(
                  ignoring: !visible,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: fecharSpotifyPlayer,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      color: visible ? Colors.black.withValues(alpha: 0.65) : Colors.transparent,
                    ),
                  ),
                ),
              ),
              Positioned(
                left: left,
                top: top,
                width: w,
                height: h,
                child: Material(
                  type: MaterialType.transparency,
                  child: _SpotifyPlayerDialog(
                    key: _spotifyDialogKey,
                    minimized: !visible,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _SpotifyPlayerDialog extends ConsumerStatefulWidget {
  final bool minimized;
  const _SpotifyPlayerDialog({super.key, this.minimized = false});

  @override
  ConsumerState<_SpotifyPlayerDialog> createState() => _SpotifyPlayerDialogState();
}

class _SpotifyPlayerDialogState extends ConsumerState<_SpotifyPlayerDialog> {
  final GlobalKey _embedKey = GlobalKey();
  int _tab = 0; // 0 = Player & Salvos (Grátis), 1 = Spotify Connect (Premium/OAuth)
  String? _selectedShowId;
  bool _busy = false;

  List<({String nome, String url})> _salvos = [];
  String? _ativoUrl;
  final _nomeCtrl = TextEditingController();
  final _urlCtrl = TextEditingController();
  bool _mostrarAdd = false;

  @override
  void initState() {
    super.initState();
    _carregarSalvos();
  }

  @override
  void dispose() {
    _nomeCtrl.dispose();
    _urlCtrl.dispose();
    super.dispose();
  }

  Future<void> _carregarSalvos() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kPrefsKey);
    List<({String nome, String url})> lista = [];
    if (raw != null && raw.isNotEmpty) {
      try {
        final dec = jsonDecode(raw) as List;
        lista = [
          for (final item in dec)
            if (item is Map && item['url'] != null)
              (nome: '${item['nome'] ?? 'Playlist'}', url: '${item['url']}'),
        ];
      } catch (_) {}
    }
    if (lista.isEmpty) {
      lista = [
        (nome: 'Deep Focus (Foco Profundo)', url: 'https://open.spotify.com/playlist/37i9dQZF1DWZeKCadgRdKQ'),
        (nome: 'Lo-Fi Beats', url: 'https://open.spotify.com/playlist/37i9dQZF1DWWQRwui0ExPn'),
      ];
    }
    if (!mounted) return;
    setState(() {
      _salvos = lista;
      _ativoUrl ??= lista.first.url;
    });
  }

  Future<void> _persistirSalvos(List<({String nome, String url})> lista) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _kPrefsKey,
      jsonEncode([for (final x in lista) {'nome': x.nome, 'url': x.url}]),
    );
  }

  Future<void> _adicionarSalvo() async {
    final url = _urlCtrl.text.trim();
    final embed = spotifyEmbedUrlFromLink(url);
    if (embed == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Cole um link válido do Spotify (open.spotify.com/playlist/..., /show/..., /track/...).')),
      );
      return;
    }
    final nome = _nomeCtrl.text.trim().isEmpty ? 'Minha Playlist / Podcast' : _nomeCtrl.text.trim();
    final nova = [..._salvos, (nome: nome, url: url)];
    setState(() {
      _salvos = nova;
      _ativoUrl = url;
      _mostrarAdd = false;
      _nomeCtrl.clear();
      _urlCtrl.clear();
    });
    await _persistirSalvos(nova);
  }

  Future<void> _removerSalvo(int index) async {
    final removed = _salvos[index];
    final nova = [..._salvos]..removeAt(index);
    setState(() {
      _salvos = nova;
      if (_ativoUrl == removed.url) {
        _ativoUrl = nova.isNotEmpty ? nova.first.url : null;
      }
    });
    await _persistirSalvos(nova);
  }

  Future<void> _cmd(String action, {String? uri, int? volumePercent}) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await ref.read(spotifyRepositoryProvider).comando(action, uri: uri, volumePercent: volumePercent);
      await Future<void>.delayed(const Duration(milliseconds: 350));
      ref.invalidate(spotifyPlayerProvider);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$e (Certifique-se de que o app do Spotify está aberto em algum dispositivo)')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _fmtMs(int ms) {
    final s = (ms / 1000).floor();
    final m = s ~/ 60;
    final sec = (s % 60).toString().padLeft(2, '0');
    return '$m:$sec';
  }

  @override
  Widget build(BuildContext context) {
    final statusAsync = ref.watch(spotifyStatusProvider);
    final st = statusAsync.asData?.value;
    final connected = st?.connected == true;
    final embedUrl = spotifyEmbedUrlFromLink(_ativoUrl);

    if (widget.minimized) {
      return Container(
        decoration: BoxDecoration(
          color: const Color(0xFF10121A),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _spGreen.withValues(alpha: 0.45)),
          boxShadow: [
            BoxShadow(color: Colors.black.withValues(alpha: 0.45), blurRadius: 18, offset: const Offset(0, 6)),
          ],
        ),
        child: Stack(
          children: [
            if (embedUrl != null)
              Padding(
                padding: const EdgeInsets.only(right: 34),
                child: SpotifyEmbedPlayer(key: _embedKey, embedUrl: embedUrl, height: 80),
              )
            else
              Center(child: Text('Spotify', style: alnText(13, weight: FontWeight.w700, color: _spGreen))),
            Positioned(
              top: 6,
              right: 6,
              child: IconButton(
                tooltip: 'Expandir Spotify',
                visualDensity: VisualDensity.compact,
                style: IconButton.styleFrom(backgroundColor: const Color(0xFF1A1E2B), foregroundColor: _spGreen),
                onPressed: () => _spotifyVisible.value = true,
                icon: const Icon(Icons.open_in_full_rounded, size: 15),
              ),
            ),
          ],
        ),
      );
    }

    return Material(
      color: const Color(0xFF10121A),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: _spGreen.withValues(alpha: 0.35)),
      ),
      elevation: 12,
      shadowColor: _spGreen.withValues(alpha: 0.2),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(18, 14, 12, 14),
            decoration: BoxDecoration(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(19)),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [_spGreen.withValues(alpha: 0.2), const Color(0xFF131622)],
              ),
              border: Border(bottom: BorderSide(color: Colors.white.withValues(alpha: 0.08))),
            ),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: _spGreen.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: _spGreen.withValues(alpha: 0.5)),
                  ),
                  child: const Icon(Icons.graphic_eq_rounded, color: _spGreen, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Spotify no Triforce', style: alnText(15.5, weight: FontWeight.w800, color: Colors.white)),
                      Text(
                        connected ? 'Conectado como ${st?.displayName ?? 'Usuário'}' : 'Continua tocando no mini-player ao minimizar',
                        style: alnText(11.5, color: _spGreen),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Adicionar playlist ou podcast',
                  onPressed: () => setState(() {
                    _tab = 0;
                    _mostrarAdd = !_mostrarAdd;
                  }),
                  icon: Icon(_mostrarAdd ? Icons.close_rounded : Icons.add_rounded, color: _spGreen, size: 21),
                ),
                IconButton(
                  tooltip: 'Minimizar para mini-player',
                  onPressed: fecharSpotifyPlayer,
                  icon: const Icon(Icons.close_fullscreen_rounded, color: Colors.white70, size: 19),
                ),
              ],
            ),
          ),
          if (connected)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
              child: Row(
                children: [
                  _SpTabChip(label: 'Player Embutido', selected: _tab == 0, onTap: () => setState(() => _tab = 0)),
                  const SizedBox(width: 8),
                  _SpTabChip(label: 'Spotify Connect (API)', selected: _tab == 1, onTap: () => setState(() => _tab = 1)),
                ],
              ),
            ),
          Expanded(
            child: _tab == 0 || !connected ? _buildEmbedTab(embedUrl) : _buildApiTab(),
          ),
        ],
      ),
    );
  }

  Widget _buildEmbedTab(String? embedUrl) {
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        if (_mostrarAdd) ...[
          Container(
            padding: const EdgeInsets.all(12),
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: const Color(0xFF161925),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: _spGreen.withValues(alpha: 0.35)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: _nomeCtrl,
                  style: alnText(13),
                  decoration: const InputDecoration(labelText: 'Nome (ex: Deep Work, Podcast X)', isDense: true),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _urlCtrl,
                  style: alnText(13),
                  decoration: const InputDecoration(
                    labelText: 'Link do Spotify',
                    hintText: 'https://open.spotify.com/playlist/...',
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 10),
                FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: _spGreen, foregroundColor: Colors.black),
                  onPressed: _adicionarSalvo,
                  icon: const Icon(Icons.check_rounded, size: 18),
                  label: const Text('Salvar e abrir no player'),
                ),
              ],
            ),
          ),
        ],
        if (embedUrl != null) ...[
          SpotifyEmbedPlayer(key: _embedKey, embedUrl: embedUrl, height: 352),
          const SizedBox(height: 14),
        ],
        Row(
          children: [
            Text('Playlists & Podcasts salvos', style: alnText(13.5, weight: FontWeight.w700, color: Colors.white)),
            const Spacer(),
            TextButton.icon(
              onPressed: () => setState(() => _mostrarAdd = !_mostrarAdd),
              icon: const Icon(Icons.add_rounded, size: 16, color: _spGreen),
              label: Text('Adicionar link', style: alnText(12, weight: FontWeight.w700, color: _spGreen)),
            ),
          ],
        ),
        const SizedBox(height: 6),
        for (var i = 0; i < _salvos.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Material(
              color: Colors.transparent,
              child: ListTile(
                onTap: () => setState(() => _ativoUrl = _salvos[i].url),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(
                    color: _ativoUrl == _salvos[i].url ? _spGreen : Colors.white.withValues(alpha: 0.08),
                  ),
                ),
                tileColor: const Color(0xFF161925),
                leading: Icon(
                  _ativoUrl == _salvos[i].url ? Icons.graphic_eq_rounded : Icons.play_circle_outline_rounded,
                  color: _ativoUrl == _salvos[i].url ? _spGreen : Colors.white70,
                ),
                title: Text(_salvos[i].nome, maxLines: 1, overflow: TextOverflow.ellipsis, style: alnText(13, weight: FontWeight.w700)),
                trailing: IconButton(
                  tooltip: 'Remover',
                  icon: const Icon(Icons.delete_outline_rounded, size: 18, color: kAlnTextSec),
                  onPressed: () => _removerSalvo(i),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildApiTab() {
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        _buildNowPlaying(),
        const SizedBox(height: 14),
        _buildPlaylists(),
        const SizedBox(height: 14),
        _buildPodcasts(),
      ],
    );
  }

  Widget _buildNowPlaying() {
    final async = ref.watch(spotifyPlayerProvider);
    return async.when(
      loading: () => const Center(
        child: Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator(color: _spGreen)),
      ),
      error: (e, _) => FlowErrorView(error: e, onRetry: () => ref.invalidate(spotifyPlayerProvider), compact: true),
      data: (p) {
        final dur = p.durationMs > 0 ? p.durationMs : 1;
        final pct = (p.progressMs / dur).clamp(0.0, 1.0);
        return Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFF161925),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _spGreen.withValues(alpha: 0.25)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: p.imageUrl != null
                        ? Image.network(p.imageUrl!, width: 56, height: 56, fit: BoxFit.cover)
                        : Container(
                            width: 56,
                            height: 56,
                            color: Colors.white10,
                            child: const Icon(Icons.music_note_rounded, color: _spGreen),
                          ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          p.trackName ?? 'Nenhum áudio em reprodução',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: alnText(14.5, weight: FontWeight.w800, color: Colors.white),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          p.artist ?? 'Abra o Spotify em um dispositivo para controlar por aqui',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: alnText(12, color: kAlnTextSec),
                        ),
                        if (p.deviceName != null) ...[
                          const SizedBox(height: 4),
                          Text('🔊 ${p.deviceName}', style: alnText(11, color: _spGreen)),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
              if (p.durationMs > 0) ...[
                const SizedBox(height: 10),
                LinearProgressIndicator(value: pct, backgroundColor: Colors.white12, color: _spGreen, minHeight: 3),
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(_fmtMs(p.progressMs), style: alnText(10.5, color: kAlnTextSec)),
                    Text(_fmtMs(p.durationMs), style: alnText(10.5, color: kAlnTextSec)),
                  ],
                ),
              ],
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    onPressed: _busy ? null : () => _cmd('prev'),
                    icon: const Icon(Icons.skip_previous_rounded, color: Colors.white, size: 26),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: _spGreen,
                      foregroundColor: Colors.black,
                      shape: const CircleBorder(),
                      padding: const EdgeInsets.all(12),
                    ),
                    onPressed: _busy ? null : () => _cmd(p.playing ? 'pause' : 'play'),
                    child: Icon(p.playing ? Icons.pause_rounded : Icons.play_arrow_rounded, size: 24),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    onPressed: _busy ? null : () => _cmd('next'),
                    icon: const Icon(Icons.skip_next_rounded, color: Colors.white, size: 26),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildPlaylists() {
    final async = ref.watch(spotifyPlaylistsProvider);
    return async.when(
      loading: () => const Center(child: CircularProgressIndicator(color: _spGreen)),
      error: (e, _) => FlowErrorView(error: e, onRetry: () => ref.invalidate(spotifyPlaylistsProvider), compact: true),
      data: (list) {
        if (list.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Playlists da conta', style: alnText(13, weight: FontWeight.w700)),
            const SizedBox(height: 8),
            for (final pl in list)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  tileColor: const Color(0xFF161925),
                  leading: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: pl.imageUrl != null
                        ? Image.network(pl.imageUrl!, width: 42, height: 42, fit: BoxFit.cover)
                        : const Icon(Icons.queue_music_rounded, color: _spGreen),
                  ),
                  title: Text(pl.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: alnText(13.5, weight: FontWeight.w700)),
                  subtitle: Text('${pl.tracksTotal} faixas', style: alnText(11.5, color: kAlnTextSec)),
                  trailing: IconButton(
                    tooltip: 'Tocar playlist',
                    icon: const Icon(Icons.play_circle_fill_rounded, color: _spGreen, size: 28),
                    onPressed: () => _cmd('play_uri', uri: pl.uri),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildPodcasts() {
    final async = ref.watch(spotifyPodcastsProvider);
    return async.when(
      loading: () => const SizedBox.shrink(),
      error: (_, _) => const SizedBox.shrink(),
      data: (shows) {
        if (shows.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Podcasts seguidos', style: alnText(13, weight: FontWeight.w700)),
            const SizedBox(height: 8),
            for (final sh in shows) ...[
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  onTap: () => setState(() => _selectedShowId = _selectedShowId == sh.id ? null : sh.id),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  tileColor: const Color(0xFF161925),
                  leading: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: sh.imageUrl != null
                        ? Image.network(sh.imageUrl!, width: 42, height: 42, fit: BoxFit.cover)
                        : const Icon(Icons.podcasts_rounded, color: _spGreen),
                  ),
                  title: Text(sh.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: alnText(13.5, weight: FontWeight.w700)),
                  subtitle: Text(sh.publisher, maxLines: 1, overflow: TextOverflow.ellipsis, style: alnText(11.5, color: kAlnTextSec)),
                  trailing: Icon(
                    _selectedShowId == sh.id ? Icons.keyboard_arrow_down_rounded : Icons.keyboard_arrow_right_rounded,
                    color: kAlnTextSec,
                  ),
                ),
              ),
              if (_selectedShowId == sh.id) _buildEpisodes(sh.id),
            ],
          ],
        );
      },
    );
  }

  Widget _buildEpisodes(String showId) {
    final async = ref.watch(spotifyPodcastEpisodiosProvider(showId));
    return async.when(
      loading: () => const Padding(
        padding: EdgeInsets.all(12),
        child: Center(child: CircularProgressIndicator(color: _spGreen)),
      ),
      error: (e, _) => FlowErrorView(error: e, onRetry: () => ref.invalidate(spotifyPodcastEpisodiosProvider(showId)), compact: true),
      data: (eps) => Padding(
        padding: const EdgeInsets.only(left: 16, bottom: 10),
        child: Column(
          children: [
            for (final ep in eps)
              ListTile(
                dense: true,
                title: Text(ep.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: alnText(12.5, weight: FontWeight.w600)),
                subtitle: Text('${ep.releaseDate} · ${_fmtMs(ep.durationMs)}', style: alnText(11, color: kAlnTextSec)),
                trailing: IconButton(
                  tooltip: 'Ouvir episódio',
                  icon: const Icon(Icons.play_arrow_rounded, color: _spGreen, size: 22),
                  onPressed: () => _cmd('play_uri', uri: ep.uri),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _SpTabChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _SpTabChip({required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(99),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? _spGreen.withValues(alpha: 0.22) : const Color(0xFF161925),
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: selected ? _spGreen : Colors.white.withValues(alpha: 0.1)),
        ),
        child: Text(label, style: alnText(12, weight: FontWeight.w700, color: selected ? Colors.white : kAlnTextSec)),
      ),
    );
  }
}
