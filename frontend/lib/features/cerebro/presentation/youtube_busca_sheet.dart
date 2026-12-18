import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/cerebro_repository.dart';
import '../data/conhecimento.dart';
import 'cerebro_theme.dart';
import 'pesquisas_screen.dart' show invalidarConhecimento;

const _kYtRed = Color(0xFFEF4444);

/// Busca vídeos do YouTube pela API (sem embed), vê os detalhes e salva em Fontes ("Vídeos avulsos" ou o canal como fonte).
///
/// Com [canalId] + [fonteId] a busca fica restrita a esse canal e o vídeo escolhido é salvo na própria fonte.
/// Devolve o `videoId` salvo (só no modo canal) ou `null`.
Future<String?> abrirBuscaYoutubeSheet(
  BuildContext context, {
  String? fonteId,
  String? canalId,
  String? canalNome,
}) {
  return showModalBottomSheet<String>(
    context: context,
    backgroundColor: kCerSurface,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      side: BorderSide(color: _kYtRed, width: 1.5),
    ),
    builder: (ctx) => FractionallySizedBox(
      heightFactor: 0.94,
      child: YoutubeBuscaSheet(fonteId: fonteId, canalId: canalId, canalNome: canalNome),
    ),
  );
}

class YoutubeBuscaSheet extends ConsumerStatefulWidget {
  const YoutubeBuscaSheet({super.key, this.fonteId, this.canalId, this.canalNome});

  final String? fonteId;
  final String? canalId;
  final String? canalNome;

  bool get noCanal => (canalId ?? '').isNotEmpty && (fonteId ?? '').isNotEmpty;

  @override
  ConsumerState<YoutubeBuscaSheet> createState() => _YoutubeBuscaSheetState();
}

class _YoutubeBuscaSheetState extends ConsumerState<YoutubeBuscaSheet> {
  final _ctrl = TextEditingController();
  Timer? _debounce;
  List<YoutubeSearchResult> _resultados = [];
  String? _nextToken;
  String _termoAtual = '';
  bool _carregando = false;
  bool _buscou = false;
  String? _erro;
  YoutubeSearchResult? _selecionado;
  bool _salvando = false;
  int _seq = 0;

  @override
  void dispose() {
    _debounce?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  void _onChanged(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), () => _buscar());
    setState(() {});
  }

  Future<void> _buscar({bool mais = false}) async {
    final termo = mais ? _termoAtual : _ctrl.text.trim();
    if (termo.length < 2) return;
    _debounce?.cancel();
    final seq = ++_seq;
    setState(() {
      _carregando = true;
      _erro = null;
      if (!mais) {
        _termoAtual = termo;
        _resultados = [];
        _nextToken = null;
      }
    });
    try {
      final p = await ref.read(cerebroRepositoryProvider).buscarYoutube(
        termo,
        pageToken: mais ? _nextToken : null,
        channelId: widget.noCanal ? widget.canalId : null,
      );
      if (!mounted || seq != _seq) return;
      setState(() {
        _resultados = mais ? [..._resultados, ...p.resultados] : p.resultados;
        _nextToken = p.nextPageToken;
        _buscou = true;
      });
    } catch (e) {
      if (!mounted || seq != _seq) return;
      setState(() => _erro = erroAmigavel(e));
    } finally {
      if (mounted && seq == _seq) setState(() => _carregando = false);
    }
  }

  Future<void> _salvarVideo(YoutubeSearchResult v) async {
    setState(() => _salvando = true);
    try {
      final fonteId = await ref.read(cerebroRepositoryProvider).salvarVideoAvulso(
        v,
        fonteId: widget.noCanal ? widget.fonteId : null,
      );
      invalidarConhecimento(ref);
      if (!mounted) return;
      if (widget.noCanal) {
        Navigator.of(context).pop(v.videoId);
        return;
      }
      final router = GoRouter.of(context);
      Navigator.of(context).pop();
      router.push('/cerebro/fontes/$fonteId');
    } catch (e) {
      if (mounted) {
        setState(() => _salvando = false);
        showCerSnack(context, erroAmigavel(e), erro: true);
      }
    }
  }

  Future<void> _adicionarCanal(YoutubeSearchResult v) async {
    setState(() => _salvando = true);
    try {
      final fonteId = await ref.read(cerebroRepositoryProvider).adicionarCanalComoFonte(v);
      invalidarConhecimento(ref);
      if (!mounted) return;
      final router = GoRouter.of(context);
      Navigator.of(context).pop();
      router.push('/cerebro/fontes/$fonteId');
    } catch (e) {
      if (mounted) {
        setState(() => _salvando = false);
        showCerSnack(context, erroAmigavel(e), erro: true);
      }
    }
  }

  String _fmtData(DateTime? d) {
    if (d == null) return '';
    return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
  }

  @override
  Widget build(BuildContext context) {
    final sel = _selecionado;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Column(
        children: [
          Center(
            child: Container(
              margin: const EdgeInsets.only(top: 10, bottom: 6),
              width: 44,
              height: 4,
              decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(2)),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 8, 8),
            child: Row(
              children: [
                const Icon(Icons.play_circle_fill_rounded, color: _kYtRed, size: 26),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    widget.noCanal && (widget.canalNome ?? '').isNotEmpty ? 'Buscar em ${widget.canalNome}' : 'Buscar no YouTube',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded, color: kCerTextSec),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: TextField(
              controller: _ctrl,
              autofocus: true,
              textInputAction: TextInputAction.search,
              onChanged: _onChanged,
              onSubmitted: (_) => _buscar(),
              style: const TextStyle(color: Colors.white, fontSize: 14),
              decoration: InputDecoration(
                hintText: widget.noCanal ? 'Pesquise um vídeo deste canal...' : 'Pesquise qualquer vídeo, aula, podcast ou palestra...',
                hintStyle: const TextStyle(color: kCerTextSec, fontSize: 13.5),
                prefixIcon: const Icon(Icons.search_rounded, color: kCerTextSec, size: 20),
                suffixIcon: _ctrl.text.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.close_rounded, color: kCerTextSec, size: 18),
                        onPressed: () {
                          _ctrl.clear();
                          setState(() {});
                        },
                      ),
                filled: true,
                fillColor: const Color(0xFF12141C),
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.08))),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.08))),
                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: _kYtRed)),
              ),
            ),
          ),
          const Divider(color: kCerBorder, height: 1),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
              children: [
                if (sel != null) ...[
                  _PreviewCard(
                    video: sel,
                    dataFmt: _fmtData(sel.publishedAt),
                    salvando: _salvando,
                    onFechar: () => setState(() => _selecionado = null),
                    onSalvar: () => _salvarVideo(sel),
                    noCanal: widget.noCanal,
                    onCanal: widget.noCanal || (sel.canalId ?? '').isEmpty ? null : () => _adicionarCanal(sel),
                  ),
                  const SizedBox(height: 16),
                ],
                if (_erro != null)
                  CerCard(
                    child: Row(
                      children: [
                        const Icon(Icons.error_outline_rounded, color: Color(0xFFF87171)),
                        const SizedBox(width: 10),
                        Expanded(child: Text(_erro!, style: const TextStyle(color: kCerTextSec, fontSize: 13))),
                      ],
                    ),
                  )
                else if (!_buscou && !_carregando)
                  const CerCard(
                    child: Text(
                      'Digite um tema ou título para encontrar vídeos. Escolha um resultado para assistir e salvar em Fontes.',
                      style: TextStyle(color: kCerTextSec, fontSize: 13),
                    ),
                  )
                else if (_buscou && _resultados.isEmpty && !_carregando)
                  const CerCard(child: Text('Nenhum vídeo encontrado para essa busca.', style: TextStyle(color: kCerTextSec, fontSize: 13))),
                if (_resultados.isNotEmpty)
                  LayoutBuilder(
                    builder: (context, c) {
                      final w = c.maxWidth;
                      final cols = w >= 1000 ? 4 : (w >= 720 ? 3 : (w >= 480 ? 2 : 1));
                      const spacing = 10.0;
                      final cardW = (w - spacing * (cols - 1)) / cols;
                      return Wrap(
                        spacing: spacing,
                        runSpacing: spacing,
                        children: [
                          for (final r in _resultados)
                            SizedBox(
                              width: cardW,
                              child: _ResultadoCard(
                                video: r,
                                selected: r.videoId == sel?.videoId,
                                dataFmt: _fmtData(r.publishedAt),
                                onTap: () => setState(() => _selecionado = r),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                if (_carregando)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 20),
                    child: Center(child: CircularProgressIndicator(color: _kYtRed)),
                  )
                else if (_nextToken != null && _resultados.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 14),
                    child: Center(
                      child: OutlinedButton.icon(
                        onPressed: () => _buscar(mais: true),
                        icon: const Icon(Icons.expand_more_rounded),
                        label: const Text('Carregar mais'),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PreviewCard extends StatelessWidget {
  final YoutubeSearchResult video;
  final String dataFmt;
  final bool salvando;
  final VoidCallback onFechar;
  final VoidCallback onSalvar;
  final VoidCallback? onCanal;
  final bool noCanal;

  const _PreviewCard({
    required this.video,
    required this.dataFmt,
    required this.salvando,
    required this.onFechar,
    required this.onSalvar,
    required this.onCanal,
    required this.noCanal,
  });

  @override
  Widget build(BuildContext context) {
    return CerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: AspectRatio(
                aspectRatio: 16 / 9,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (video.thumbnail != null)
                      Image.network(video.thumbnail!, fit: BoxFit.cover, errorBuilder: (_, _, _) => Container(color: Colors.black26))
                    else
                      Container(color: Colors.black26),
                    if ((video.duracao ?? '').isNotEmpty)
                      Positioned(
                        right: 8,
                        bottom: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                          decoration: BoxDecoration(color: Colors.black87, borderRadius: BorderRadius.circular(5)),
                          child: Text(video.duracao!, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(video.titulo, style: const TextStyle(color: Colors.white, fontSize: 14.5, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 3),
                    Text(
                      [video.canalNome, dataFmt].where((s) => s.isNotEmpty).join(' · '),
                      style: const TextStyle(color: kCerTextSec, fontSize: 12),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Fechar detalhes',
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.close_rounded, color: kCerTextSec, size: 18),
                onPressed: onFechar,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: kCerPrimary),
                onPressed: salvando ? null : onSalvar,
                icon: const Icon(Icons.bookmark_add_rounded, size: 18),
                label: Text(salvando ? 'Salvando…' : 'Salvar vídeo'),
              ),
              OutlinedButton.icon(
                onPressed: () => launchUrl(
                  Uri.parse('https://www.youtube.com/watch?v=${video.videoId}'),
                  mode: LaunchMode.externalApplication,
                ),
                icon: const Icon(Icons.open_in_new_rounded, size: 18),
                label: const Text('Abrir no YouTube'),
              ),
              if (!noCanal)
                OutlinedButton.icon(
                  onPressed: salvando ? null : onCanal,
                  icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
                  label: const Text('Adicionar canal como Fonte'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ResultadoCard extends StatelessWidget {
  final YoutubeSearchResult video;
  final bool selected;
  final String dataFmt;
  final VoidCallback onTap;

  const _ResultadoCard({required this.video, required this.selected, required this.dataFmt, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(11),
        child: Container(
          decoration: BoxDecoration(
            color: const Color(0xFF141722),
            borderRadius: BorderRadius.circular(11),
            border: Border.all(color: selected ? kCerPrimary : Colors.white.withValues(alpha: 0.08), width: selected ? 1.5 : 1),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Stack(
                children: [
                  ClipRRect(
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(10)),
                    child: AspectRatio(
                      aspectRatio: 16 / 9,
                      child: video.thumbnail == null
                          ? Container(color: Colors.black26)
                          : Image.network(
                              video.thumbnail!,
                              fit: BoxFit.cover,
                              width: double.infinity,
                              errorBuilder: (_, _, _) => Container(color: Colors.black26),
                            ),
                    ),
                  ),
                  if ((video.duracao ?? '').isNotEmpty)
                    Positioned(
                      right: 6,
                      bottom: 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                        decoration: BoxDecoration(color: Colors.black87, borderRadius: BorderRadius.circular(4)),
                        child: Text(video.duracao!, style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w700)),
                      ),
                    ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.all(8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      video.titulo,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700, height: 1.25),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      [video.canalNome, dataFmt].where((s) => s.isNotEmpty).join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: kCerTextSec, fontSize: 10.5),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
