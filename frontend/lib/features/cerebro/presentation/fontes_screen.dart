import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../alinhamento/presentation/spotify_embed_widget.dart';
import '../data/cerebro_repository.dart';
import '../data/conhecimento.dart';
import 'cer_widgets.dart';
import 'cerebro_theme.dart';
import 'cursos_screen.dart' show CerBottomNav;
import 'pesquisas_screen.dart' show invalidarConhecimento;
import 'materiais_epicos_widget.dart';
import 'youtube_busca_sheet.dart';
import 'youtube_embed_widget.dart';

/// Fontes de inspiração: quem e o que te inspira.
class FontesScreen extends ConsumerStatefulWidget {
  const FontesScreen({super.key});

  @override
  ConsumerState<FontesScreen> createState() => _FontesScreenState();
}

class _FontesScreenState extends ConsumerState<FontesScreen> {
  final _busca = TextEditingController();
  String _filtroRede = 'todas';
  bool _soNovosVideos = false;

  @override
  void dispose() {
    _busca.dispose();
    super.dispose();
  }

  List<Fonte> _filtrar(List<Fonte> fontes) {
    final q = _busca.text.trim().toLowerCase();
    return fontes.where((f) {
      if (_soNovosVideos && f.novosVideosYoutube <= 0) return false;
      if (_filtroRede != 'todas' && (f.redeSocial ?? 'outro') != _filtroRede) return false;
      if (q.isEmpty) return true;
      return f.nome.toLowerCase().contains(q) ||
          (f.categoria ?? '').toLowerCase().contains(q) ||
          f.frases.any((x) => x.toLowerCase().contains(q));
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(fontesProvider);
    return Scaffold(
      backgroundColor: kCerBg,
      bottomNavigationBar: const CerBottomNav(index: 4),
      appBar: AppBar(
        backgroundColor: kCerBg,
        surfaceTintColor: Colors.transparent,
        titleSpacing: 20,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'SEGUNDO CÉREBRO',
              style: TextStyle(color: kCerPrimary, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1.4),
            ),
            Text(
              'Fontes de inspiração',
              style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w700),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Buscar vídeo no YouTube',
            icon: const Icon(Icons.smart_display_rounded, color: Color(0xFFEF4444), size: 24),
            onPressed: () async {
              await abrirBuscaYoutubeSheet(context);
              invalidarConhecimento(ref);
            },
          ),
          IconButton(
            tooltip: 'Garimpo de Materiais Épicos 💎',
            icon: const Text('💎', style: TextStyle(fontSize: 20)),
            onPressed: () => abrirMateriaisEpicosModal(context),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator(color: kCerPrimary)),
        error: (e, _) => Center(
          child: Text(erroAmigavel(e), style: const TextStyle(color: kCerTextSec)),
        ),
        data: (d) {
          final totalYt = d.fontes.where((f) => f.redeSocial == 'youtube').length;
          final totalNovos = d.fontes.fold<int>(0, (s, f) => s + f.novosVideosYoutube);
          final totalFrases = d.fontes.fold<int>(0, (s, f) => s + f.frases.length);
          final redesPresentes = <String>{
            for (final f in d.fontes) (f.redeSocial ?? 'outro'),
          }.toList();
          final filtradas = _filtrar(d.fontes);

          return RefreshIndicator(
            color: kCerPrimary,
            onRefresh: () async => invalidarConhecimento(ref),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 96),
              children: [
                _HeroFontesBanner(
                  totalFontes: d.fontes.length,
                  totalYoutube: totalYt,
                  totalNovos: totalNovos,
                  totalFrases: totalFrases,
                  soNovosVideos: _soNovosVideos,
                  onToggleNovos: totalNovos > 0 ? () => setState(() => _soNovosVideos = !_soNovosVideos) : null,
                ),
                const SizedBox(height: 12),
                _BuscarYoutubeBanner(
                  onTap: () async {
                    await abrirBuscaYoutubeSheet(context);
                    invalidarConhecimento(ref);
                  },
                ),
                const SizedBox(height: 12),
                const MateriaisEpicosCard(),
                const SizedBox(height: 14),
                _FiltrosFontesBar(
                  busca: _busca,
                  filtroRede: _filtroRede,
                  redes: redesPresentes,
                  onChangedBusca: () => setState(() {}),
                  onSelectRede: (r) => setState(() => _filtroRede = r),
                ),
                const SizedBox(height: 14),
                if (filtradas.isEmpty)
                  CerCard(
                    child: Column(
                      children: [
                        const Icon(Icons.auto_awesome_rounded, color: kCerPrimary, size: 32),
                        const SizedBox(height: 8),
                        Text(
                          d.fontes.isEmpty
                              ? 'Nenhuma fonte ainda. Peça ao Tri no canto inferior direito para adicionar uma nova fonte!'
                              : 'Nenhuma fonte encontrada com os filtros atuais.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: kCerTextSec, fontSize: 13.5),
                        ),
                      ],
                    ),
                  )
                else
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final w = constraints.maxWidth;
                      final cols = w >= 1080 ? 3 : (w >= 660 ? 2 : 1);
                      final spacing = 12.0;
                      final cardW = (w - spacing * (cols - 1)) / cols;
                      return Wrap(
                        spacing: spacing,
                        runSpacing: spacing,
                        children: [
                          for (final f in filtradas)
                            SizedBox(
                              width: cardW,
                              child: _EpicFonteCard(
                                fonte: f,
                                onTap: () async {
                                  await context.push('/cerebro/fontes/${f.id}');
                                  invalidarConhecimento(ref);
                                },
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                const SizedBox(height: 20),
                _TodasAnotacoesFontesCard(
                  fontes: d.fontes,
                  busca: _busca.text,
                  onAbrirFonte: (fonteId) async {
                    await context.push('/cerebro/fontes/$fonteId');
                    invalidarConhecimento(ref);
                    ref.invalidate(todasAnotacoesFontesProvider);
                  },
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _BuscarYoutubeBanner extends StatelessWidget {
  final VoidCallback onTap;
  const _BuscarYoutubeBanner({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: const Color(0xFF12141C),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFEF4444).withValues(alpha: 0.4)),
          ),
          child: const Row(
            children: [
              Icon(Icons.search_rounded, color: kCerTextSec, size: 20),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Buscar qualquer vídeo no YouTube...',
                  style: TextStyle(color: kCerTextSec, fontSize: 13.5),
                ),
              ),
              Icon(Icons.play_circle_fill_rounded, color: Color(0xFFEF4444), size: 22),
            ],
          ),
        ),
      ),
    );
  }
}

class _HeroFontesBanner extends StatelessWidget {
  final int totalFontes;
  final int totalYoutube;
  final int totalNovos;
  final int totalFrases;
  final bool soNovosVideos;
  final VoidCallback? onToggleNovos;

  const _HeroFontesBanner({
    required this.totalFontes,
    required this.totalYoutube,
    required this.totalNovos,
    required this.totalFrases,
    required this.soNovosVideos,
    this.onToggleNovos,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            kCerPrimary.withValues(alpha: 0.18),
            const Color(0xFF151823),
            const Color(0xFFEF4444).withValues(alpha: 0.10),
          ],
        ),
        border: Border.all(color: kCerPrimary.withValues(alpha: 0.32)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Quem e o que te inspira',
                      style: TextStyle(color: Colors.white, fontSize: 16.5, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 3),
                    const Text(
                      'Acompanhe canais, revise referências e assista novos vídeos sem sair do Triforce.',
                      style: TextStyle(color: kCerTextSec, fontSize: 12.5),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(99),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.smart_toy_rounded, color: kCerPrimary, size: 15),
                    SizedBox(width: 6),
                    Text(
                      'Adicione novas fontes pelo Tri',
                      style: TextStyle(color: Colors.white70, fontSize: 11.5, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _StatPill(icon: Icons.groups_rounded, label: 'Fontes', value: '$totalFontes', color: kCerPrimary),
              _StatPill(icon: Icons.play_circle_fill_rounded, label: 'YouTube', value: '$totalYoutube', color: const Color(0xFFEF4444)),
              _StatPill(
                icon: Icons.notifications_active_rounded,
                label: soNovosVideos ? 'Filtrando novos' : 'Vídeos novos',
                value: '$totalNovos',
                color: totalNovos > 0 ? const Color(0xFFF87171) : kCerTextSec,
                active: soNovosVideos,
                onTap: onToggleNovos,
              ),
              _StatPill(icon: Icons.format_quote_rounded, label: 'Frases', value: '$totalFrases', color: const Color(0xFF38BDF8)),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;
  final bool active;
  final VoidCallback? onTap;

  const _StatPill({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
    this.active = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final child = Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
      decoration: BoxDecoration(
        color: active ? color.withValues(alpha: 0.22) : Colors.black.withValues(alpha: 0.28),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: active ? color : Colors.white.withValues(alpha: 0.08)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: color),
          const SizedBox(width: 6),
          Text(value, style: const TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.w800)),
          const SizedBox(width: 5),
          Text(label, style: const TextStyle(color: kCerTextSec, fontSize: 12)),
        ],
      ),
    );
    if (onTap == null) return child;
    return InkWell(onTap: onTap, borderRadius: BorderRadius.circular(12), child: child);
  }
}

class _FiltrosFontesBar extends StatelessWidget {
  final TextEditingController busca;
  final String filtroRede;
  final List<String> redes;
  final VoidCallback onChangedBusca;
  final ValueChanged<String> onSelectRede;

  const _FiltrosFontesBar({
    required this.busca,
    required this.filtroRede,
    required this.redes,
    required this.onChangedBusca,
    required this.onSelectRede,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: busca,
          onChanged: (_) => onChangedBusca(),
          style: const TextStyle(color: Colors.white, fontSize: 13.5),
          decoration: InputDecoration(
            hintText: 'Buscar fonte, categoria ou frase...',
            hintStyle: const TextStyle(color: kCerTextSec, fontSize: 13.5),
            prefixIcon: const Icon(Icons.search_rounded, color: kCerTextSec, size: 19),
            suffixIcon: busca.text.isEmpty
                ? null
                : IconButton(
                    icon: const Icon(Icons.close_rounded, color: kCerTextSec, size: 18),
                    onPressed: () {
                      busca.clear();
                      onChangedBusca();
                    },
                  ),
            filled: true,
            fillColor: const Color(0xFF12141C),
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.08))),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.08))),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: kCerPrimary)),
          ),
        ),
        if (redes.length > 1) ...[
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _FilterChip(label: 'Todas', selected: filtroRede == 'todas', onTap: () => onSelectRede('todas')),
                for (final r in redes)
                  Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: _FilterChip(label: rotulo(kRedes, r), selected: filtroRede == r, onTap: () => onSelectRede(r)),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _FilterChip({required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(99),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? kCerPrimary.withValues(alpha: 0.22) : const Color(0xFF12141C),
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: selected ? kCerPrimary : Colors.white.withValues(alpha: 0.08)),
        ),
        child: Text(
          label,
          style: TextStyle(color: selected ? Colors.white : kCerTextSec, fontSize: 12, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}

class _EpicFonteCard extends StatelessWidget {
  final Fonte fonte;
  final VoidCallback onTap;
  const _EpicFonteCard({required this.fonte, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final temNovos = fonte.novosVideosYoutube > 0;
    final isYt = fonte.redeSocial == 'youtube';
    final borderColor = temNovos
        ? const Color(0xFFEF4444).withValues(alpha: 0.55)
        : (isYt ? kCerPrimary.withValues(alpha: 0.28) : Colors.white.withValues(alpha: 0.08));

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                const Color(0xFF151822),
                temNovos ? const Color(0xFF1E1318) : const Color(0xFF0E1017),
              ],
            ),
            border: Border.all(color: borderColor),
            boxShadow: temNovos
                ? [BoxShadow(color: const Color(0xFFEF4444).withValues(alpha: 0.14), blurRadius: 18, offset: const Offset(0, 6))]
                : null,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _FonteAvatar(fonte: fonte, size: 50),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                fonte.nome,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800),
                              ),
                            ),
                            if (temNovos)
                              Container(
                                margin: const EdgeInsets.only(left: 6),
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFEF4444).withValues(alpha: 0.2),
                                  borderRadius: BorderRadius.circular(99),
                                  border: Border.all(color: const Color(0xFFEF4444).withValues(alpha: 0.6)),
                                ),
                                child: Text(
                                  '▶ ${fonte.novosVideosYoutube} novo${fonte.novosVideosYoutube > 1 ? 's' : ''}',
                                  style: const TextStyle(color: Color(0xFFFCA5A5), fontSize: 11, fontWeight: FontWeight.w800),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 5),
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            if ((fonte.categoria ?? '').isNotEmpty)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: kCerPrimary.withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  fonte.categoria!,
                                  style: const TextStyle(color: Color(0xFFC4B5FD), fontSize: 11, fontWeight: FontWeight.w600),
                                ),
                              ),
                            NotaEstrelas(nota: fonte.inspiracao, size: 13),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (fonte.frases.isNotEmpty) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.only(left: 10),
                  decoration: BoxDecoration(
                    border: Border(left: BorderSide(color: kCerPrimary.withValues(alpha: 0.7), width: 2.5)),
                  ),
                  child: Text(
                    '“${fonte.frases.first}”',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white70, fontStyle: FontStyle.italic, fontSize: 12.5, height: 1.35),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '📚 ${fonte.livros.length} · 🔎 ${fonte.pesquisas.length} · 💬 ${fonte.frases.length} · ${fonte.statusRevisao}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: kCerTextSec, fontSize: 11.5),
                    ),
                  ),
                  if (isYt)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                      decoration: BoxDecoration(
                        color: temNovos ? const Color(0xFFEF4444).withValues(alpha: 0.2) : Colors.white.withValues(alpha: 0.06),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.play_arrow_rounded, size: 14, color: temNovos ? const Color(0xFFFCA5A5) : Colors.white70),
                          const SizedBox(width: 3),
                          Text(
                            temNovos ? 'Assistir' : 'Vídeos',
                            style: TextStyle(
                              color: temNovos ? const Color(0xFFFCA5A5) : Colors.white70,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FonteAvatar extends StatelessWidget {
  final Fonte fonte;
  final double size;
  const _FonteAvatar({required this.fonte, this.size = 48});

  @override
  Widget build(BuildContext context) {
    final isYt = fonte.redeSocial == 'youtube';
    final temNovos = fonte.novosVideosYoutube > 0;
    final avatarUrl = fonte.ytAvatarUrl;
    final iniciais = fonte.nome.trim().isEmpty
        ? '?'
        : fonte.nome.trim().split(RegExp(r'\s+')).take(2).map((p) => p[0].toUpperCase()).join();

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: size,
          height: size,
          padding: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              colors: temNovos
                  ? const [Color(0xFFEF4444), Color(0xFFF97316)]
                  : isYt
                      ? const [Color(0xFFEF4444), kCerPrimary]
                      : [kCerPrimary, const Color(0xFF38BDF8)],
            ),
          ),
          child: ClipOval(
            child: Container(
              color: const Color(0xFF141620),
              child: avatarUrl != null && avatarUrl.isNotEmpty
                  ? Image.network(
                      avatarUrl,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => Center(
                        child: Text(iniciais, style: TextStyle(color: Colors.white, fontSize: size * 0.34, fontWeight: FontWeight.w800)),
                      ),
                    )
                  : Center(
                      child: Text(iniciais, style: TextStyle(color: Colors.white, fontSize: size * 0.34, fontWeight: FontWeight.w800)),
                    ),
            ),
          ),
        ),
        Positioned(
          right: -2,
          bottom: -2,
          child: Container(
            width: 20,
            height: 20,
            decoration: BoxDecoration(
              color: isYt ? const Color(0xFFEF4444) : const Color(0xFF1F2433),
              shape: BoxShape.circle,
              border: Border.all(color: const Color(0xFF0E1017), width: 2),
            ),
            child: Center(
              child: isYt
                  ? const Icon(Icons.play_arrow_rounded, size: 12, color: Colors.white)
                  : Text(rotulo(kRedes, fonte.redeSocial).split(' ').first, style: const TextStyle(fontSize: 10)),
            ),
          ),
        ),
      ],
    );
  }
}

/// Visualização de fonte (ou criação se `id == null`), com botão dedicado para editar.
class FonteFormScreen extends ConsumerWidget {
  final String? id;
  const FonteFormScreen({super.key, this.id});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref
        .watch(fontesProvider)
        .when(
          loading: () => const Scaffold(
            backgroundColor: kCerBg,
            body: Center(child: CircularProgressIndicator(color: kCerPrimary)),
          ),
          error: (e, _) => Scaffold(
            backgroundColor: kCerBg,
            appBar: AppBar(backgroundColor: kCerBg),
            body: Center(
              child: Text(erroAmigavel(e), style: const TextStyle(color: kCerTextSec)),
            ),
          ),
          data: (d) {
            if (id == null) return _FonteForm(f: null, d: d);
            final f = d.fontes.where((x) => x.id == id).firstOrNull;
            if (f == null) {
              return Scaffold(
                backgroundColor: kCerBg,
                appBar: AppBar(backgroundColor: kCerBg, iconTheme: const IconThemeData(color: Colors.white)),
                body: const Center(child: Text('Fonte não encontrada.', style: TextStyle(color: kCerTextSec))),
              );
            }
            return _FonteViewScreen(f: f);
          },
        );
  }
}

class _FonteEditScreen extends ConsumerWidget {
  final String id;
  const _FonteEditScreen({required this.id});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref
        .watch(fontesProvider)
        .when(
          loading: () => const Scaffold(
            backgroundColor: kCerBg,
            body: Center(child: CircularProgressIndicator(color: kCerPrimary)),
          ),
          error: (e, _) => Scaffold(
            backgroundColor: kCerBg,
            appBar: AppBar(backgroundColor: kCerBg),
            body: Center(
              child: Text(erroAmigavel(e), style: const TextStyle(color: kCerTextSec)),
            ),
          ),
          data: (d) => _FonteForm(f: d.fontes.where((x) => x.id == id).firstOrNull, d: d),
        );
  }
}

class _FonteViewScreen extends ConsumerWidget {
  final Fonte f;
  const _FonteViewScreen({required this.f});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: kCerBg,
      appBar: AppBar(
        backgroundColor: kCerBg,
        surfaceTintColor: Colors.transparent,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text(f.nome, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: kCerPrimary.withValues(alpha: 0.2),
                foregroundColor: Colors.white,
                side: BorderSide(color: kCerPrimary.withValues(alpha: 0.5)),
              ),
              onPressed: () async {
                await Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => _FonteEditScreen(id: f.id)),
                );
                invalidarConhecimento(ref);
              },
              icon: const Icon(Icons.edit_rounded, size: 16),
              label: const Text('Editar'),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 48),
        children: [
          CerCard(
            child: Row(
              children: [
                _FonteAvatar(fonte: f, size: 58),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(f.nome, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            '${rotulo(kRedes, f.redeSocial)}${(f.categoria ?? '').isNotEmpty ? ' · ${f.categoria}' : ''}',
                            style: const TextStyle(color: kCerTextSec, fontSize: 12.5),
                          ),
                          NotaEstrelas(nota: f.inspiracao, size: 14),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton.tonal(
                  onPressed: () async {
                    await ref.read(cerebroRepositoryProvider).revisarFonte(f.id);
                    invalidarConhecimento(ref);
                    if (context.mounted) showCerSnack(context, 'Revisão registrada!');
                  },
                  child: const Text('Revisar agora'),
                ),
              ],
            ),
          ),
          if (f.redeSocial == 'youtube') ...[
            const SizedBox(height: 18),
            _YoutubeFonteSection(fonte: f),
          ] else if (f.redeSocial == 'podcast' && spotifyEmbedUrlFromLink(f.link) != null) ...[
            const SizedBox(height: 18),
            const Text('Podcast no Spotify', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            CerCard(
              child: SpotifyEmbedPlayer(embedUrl: spotifyEmbedUrlFromLink(f.link)!, height: 352),
            ),
          ],
          if (f.frases.isNotEmpty) ...[
            const SizedBox(height: 20),
            const Text('Frases marcantes', style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            for (final frase in f.frases)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: CerCard(
                  child: Container(
                    padding: const EdgeInsets.only(left: 10),
                    decoration: BoxDecoration(border: Border(left: BorderSide(color: kCerPrimary.withValues(alpha: 0.7), width: 2.5))),
                    child: Text('“$frase”', style: const TextStyle(color: Colors.white70, fontStyle: FontStyle.italic, fontSize: 13.5)),
                  ),
                ),
              ),
          ],
          if ((f.notas ?? '').trim().isNotEmpty) ...[
            const SizedBox(height: 20),
            const Text('Notas da fonte', style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            CerCard(
              child: SelectableText(f.notas!, style: const TextStyle(color: Colors.white70, fontSize: 13.5, height: 1.45)),
            ),
          ],
          if (f.habilidades.isNotEmpty) ...[
            const SizedBox(height: 20),
            const Text('Habilidades conectadas', style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final h in f.habilidades)
                  Chip(
                    backgroundColor: const Color(0xFF171923),
                    side: BorderSide(color: kCerPrimary.withValues(alpha: 0.35)),
                    label: Text(h.nome, style: const TextStyle(color: Colors.white, fontSize: 12.5)),
                  ),
              ],
            ),
          ],
          if (f.livros.isNotEmpty || f.pesquisas.isNotEmpty) ...[
            const SizedBox(height: 20),
            const Text('Conectados a esta fonte', style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            for (final l in f.livros)
              ItemConectado(
                emoji: '📚',
                item: (id: l.id, titulo: l.titulo, sub: l.sub, status: l.status),
                rota: '/cerebro/biblioteca/${l.id}',
              ),
            for (final p in f.pesquisas)
              ItemConectado(
                emoji: '🔎',
                item: (id: p.id, titulo: p.titulo, sub: rotulo(kStatusPesquisa, p.status), status: p.status),
                rota: '/cerebro/pesquisas/${p.id}',
              ),
          ],
        ],
      ),
    );
  }
}

class _FonteForm extends ConsumerStatefulWidget {
  final Fonte? f;
  final FontesPayload d;
  const _FonteForm({required this.f, required this.d});

  @override
  ConsumerState<_FonteForm> createState() => _FonteFormState();
}

class _FonteFormState extends ConsumerState<_FonteForm> {
  Fonte? get f => widget.f;
  late final _nome = TextEditingController(text: f?.nome);
  late final _link = TextEditingController(text: f?.link);
  late final _categoria = TextEditingController(text: f?.categoria);
  late final _notas = TextEditingController(text: f?.notas);
  late final List<TextEditingController> _frases = [
    for (final x in f?.frases ?? const <String>[]) TextEditingController(text: x),
  ];
  late String? _rede = f?.redeSocial;
  late int? _inspiracao = f?.inspiracao;
  late final Set<String> _habs = {for (final h in f?.habilidades ?? const <HabRef>[]) h.id};
  bool _salvando = false;
  bool _redeEscolhidaManual = false;

  @override
  void dispose() {
    for (final c in [_nome, _link, _categoria, _notas, ..._frases]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _salvar() async {
    if (_nome.text.trim().isEmpty) {
      showCerSnack(context, 'Dê um nome à fonte.', erro: true);
      return;
    }
    setState(() => _salvando = true);
    try {
      await ref.read(cerebroRepositoryProvider).salvarFonte({
        'id': ?f?.id,
        'nome': _nome.text.trim(),
        'redeSocial': _rede,
        'link': _link.text.trim(),
        'categoria': _categoria.text.trim(),
        'inspiracao': _inspiracao,
        'frases': [for (final x in _frases) x.text.trim()],
        'habilidades': _habs.toList(),
        'notas': _notas.text.trim(),
      });
      invalidarConhecimento(ref);
      if (mounted) context.pop();
    } catch (e) {
      if (mounted) {
        setState(() => _salvando = false);
        showCerSnack(context, erroAmigavel(e), erro: true);
      }
    }
  }

  Future<void> _revisar() async {
    try {
      await ref.read(cerebroRepositoryProvider).revisarFonte(f!.id, inspiracao: _inspiracao);
      invalidarConhecimento(ref);
      if (mounted) showCerSnack(context, '✨ Revisão registrada.');
    } catch (e) {
      if (mounted) showCerSnack(context, erroAmigavel(e), erro: true);
    }
  }

  static String? _redeDoLink(String url) {
    final u = url.toLowerCase();
    if (u.contains('youtube.com') || u.contains('youtu.be')) return 'youtube';
    if (u.contains('instagram.com')) return 'instagram';
    if (u.contains('tiktok.com')) return 'tiktok';
    if (u.contains('twitter.com') || u.contains('x.com/')) return 'x';
    if (u.contains('linkedin.com')) return 'linkedin';
    if (u.contains('spotify.com') || u.contains('podcasts.apple.com')) return 'podcast';
    return null;
  }

  void _onLinkChanged(String v) {
    final detectada = _redeDoLink(v);
    setState(() {
      if (detectada != null && detectada != _rede && (_rede == null || !_redeEscolhidaManual)) _rede = detectada;
    });
  }

  Future<void> _confirmarExcluir() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kCerSurface,
        title: const Text('Excluir fonte?', style: TextStyle(color: Colors.white)),
        content: Text(
          'A fonte "${f!.nome}" e os vídeos/anotações ligados a ela serão removidos. Essa ação não pode ser desfeita.',
          style: const TextStyle(color: kCerTextSec),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFEF4444)),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await ref.read(cerebroRepositoryProvider).excluirFonte(f!.id);
    invalidarConhecimento(ref);
    if (mounted) context.pop();
  }

  Widget _bloco(IconData icon, String titulo, Widget child, {String? dica}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: CerCard(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(color: kCerPrimary.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(9)),
                  child: Icon(icon, size: 16, color: kCerPrimary),
                ),
                const SizedBox(width: 10),
                Text(titulo, style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w800)),
              ],
            ),
            if (dica != null) ...[
              const SizedBox(height: 6),
              Text(dica, style: const TextStyle(color: kCerTextSec, fontSize: 12)),
            ],
            const SizedBox(height: 14),
            child,
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final linkTxt = _link.text.trim();
    return Scaffold(
      backgroundColor: kCerBg,
      appBar: AppBar(
        backgroundColor: kCerBg,
        surfaceTintColor: Colors.transparent,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text(
          f == null ? 'Nova fonte' : 'Editar fonte',
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
        ),
        actions: [
          if (linkTxt.startsWith('http'))
            IconButton(
              tooltip: 'Abrir link',
              icon: const Icon(Icons.open_in_new_rounded, color: Colors.white),
              onPressed: () => launchUrl(Uri.parse(linkTxt), mode: LaunchMode.externalApplication),
            ),
          if (f != null)
            IconButton(
              tooltip: 'Excluir',
              icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFFF87171)),
              onPressed: _confirmarExcluir,
            ),
          const SizedBox(width: 4),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          decoration: const BoxDecoration(
            color: kCerBg,
            border: Border(top: BorderSide(color: kCerBorder)),
          ),
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                      onPressed: _salvando ? null : () => context.pop(),
                      child: const Text('Cancelar'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(backgroundColor: kCerPrimary, minimumSize: const Size.fromHeight(48)),
                      onPressed: _salvando ? null : _salvar,
                      icon: _salvando
                          ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : const Icon(Icons.check_rounded, size: 18),
                      label: Text(_salvando ? 'Salvando…' : 'Salvar fonte'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              if (f != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: CerCard(
                    child: Row(
                      children: [
                        _FonteAvatar(fonte: f!, size: 56),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(f!.nome, style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800)),
                              const SizedBox(height: 3),
                              Text(
                                '${rotulo(kRedes, f!.redeSocial)}${(f!.categoria ?? '').isNotEmpty ? ' · ${f!.categoria}' : ''}',
                                style: const TextStyle(color: kCerTextSec, fontSize: 12.5),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${f!.statusRevisao}${f!.ultimaRevisao != null ? ' · revisada em ${dataHora(f!.ultimaRevisao!)}' : ''}',
                                style: const TextStyle(color: kCerTextSec, fontSize: 11.5),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton.tonal(onPressed: _revisar, child: const Text('Revisar agora')),
                      ],
                    ),
                  ),
                ),
              _bloco(
                Icons.badge_rounded,
                'Identidade',
                Column(
                  children: [
                    TextField(
                      controller: _nome,
                      style: cerTxt,
                      decoration: cerDec('Nome da fonte', hint: 'Pessoa, canal, perfil, autor…'),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _link,
                      keyboardType: TextInputType.url,
                      onChanged: _onLinkChanged,
                      style: cerTxt,
                      decoration: cerDec('Link (opcional)', hint: 'Cole o link do canal ou perfil — a rede é detectada sozinha'),
                    ),
                    const SizedBox(height: 14),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final (api, label, emoji) in kRedes)
                            ChoiceChip(
                              selected: _rede == api,
                              onSelected: (s) => setState(() {
                                _rede = s ? api : null;
                                _redeEscolhidaManual = s;
                              }),
                              label: Text('$emoji $label'),
                              showCheckmark: false,
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              _bloco(
                Icons.category_rounded,
                'Classificação',
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      controller: _categoria,
                      style: cerTxt,
                      decoration: cerDec('Categoria', hint: 'Negócios, saúde, espiritualidade…'),
                    ),
                    if (widget.d.categorias.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            for (final c in widget.d.categorias)
                              ActionChip(
                                visualDensity: VisualDensity.compact,
                                label: Text(c, style: const TextStyle(fontSize: 12)),
                                onPressed: () => setState(() => _categoria.text = c),
                              ),
                          ],
                        ),
                      ),
                    const SizedBox(height: 16),
                    const Text('Quanto essa fonte te inspira? (1–5)', style: TextStyle(color: kCerTextSec, fontSize: 12.5)),
                    const SizedBox(height: 6),
                    NotaEstrelas(nota: _inspiracao, size: 32, onChanged: (v) => setState(() => _inspiracao = v)),
                  ],
                ),
              ),
              _bloco(
                Icons.hub_rounded,
                'Habilidades conectadas',
                HabilidadesSelector(opcoes: widget.d.habilidades, selecionadas: _habs, onChanged: () => setState(() {})),
                dica: 'Ligue esta fonte às habilidades do Triforce que ela ajuda a desenvolver.',
              ),
              _bloco(
                Icons.format_quote_rounded,
                'Frases marcantes',
                FrasesEditor(controllers: _frases),
              ),
              _bloco(
                Icons.sticky_note_2_rounded,
                'Notas',
                TextField(
                  controller: _notas,
                  minLines: 3,
                  maxLines: 10,
                  style: cerTxt,
                  decoration: cerDec('Por que essa fonte te inspira?'),
                ),
              ),
              if (f != null) ...[
                _bloco(
                  Icons.link_rounded,
                  'Conectados a esta fonte',
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SecaoTitulo('Livros (${f!.livros.length})', icon: Icons.menu_book_rounded),
                      if (f!.livros.isEmpty)
                        Text(
                          'Livros com "Fonte de inspiração" = ${f!.nome} aparecem aqui.',
                          style: const TextStyle(color: kCerTextSec, fontSize: 13),
                        ),
                      for (final l in f!.livros) ItemConectado(emoji: '📚', item: l, rota: '/cerebro/biblioteca/${l.id}'),
                      const SizedBox(height: 12),
                      SecaoTitulo('Pesquisas (${f!.pesquisas.length})', icon: Icons.search_rounded),
                      if (f!.pesquisas.isEmpty)
                        const Text(
                          'Escolha esta fonte numa pesquisa para conectá-las.',
                          style: TextStyle(color: kCerTextSec, fontSize: 13),
                        ),
                      for (final p in f!.pesquisas)
                        ItemConectado(
                          emoji: '🔎',
                          item: (id: p.id, titulo: p.titulo, sub: rotulo(kStatusPesquisa, p.status), status: p.status),
                          rota: '/cerebro/pesquisas/${p.id}',
                        ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _YoutubeFonteSection extends ConsumerStatefulWidget {
  final Fonte fonte;
  const _YoutubeFonteSection({required this.fonte});

  @override
  ConsumerState<_YoutubeFonteSection> createState() => _YoutubeFonteSectionState();
}

class _YoutubeFonteSectionState extends ConsumerState<_YoutubeFonteSection> {
  String? _selectedVideoId;
  String? _savedLastVideoId;
  final Map<String, double> _savedPositions = {};
  SharedPreferences? _prefs;
  String? _notesVideoId;
  String _filtroVideos = 'nao_vistos';
  YoutubeVideo? _currentVideo;
  final _videoNotasCtrl = TextEditingController();
  ProviderContainer? _container;
  List<YoutubePrint> _prints = [];
  Timer? _autoSaveTimer;
  Timer? _autoSyncTimer;
  bool _syncing = false;
  bool _savingNotas = false;
  bool _dirtyNotas = false;
  bool _uploadingPrint = false;
  bool _notasSalvas = false;

  @override
  void initState() {
    super.initState();
    _carregarPrefs();
    _autoSyncTimer = Timer.periodic(const Duration(minutes: 5), (_) {
      if (mounted && !_syncing && (widget.fonte.link ?? '').trim().isNotEmpty) _sincronizar(silencioso: true);
    });
  }

  Future<void> _carregarPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    final last = prefs.getString('yt_last_video_${widget.fonte.id}');
    final posMap = <String, double>{};
    for (final k in prefs.getKeys()) {
      if (k.startsWith('yt_pos_')) {
        final v = prefs.getDouble(k);
        if (v != null && v > 0) posMap[k.substring(7)] = v;
      }
    }
    setState(() {
      _prefs = prefs;
      _savedLastVideoId = last;
      _savedPositions.addAll(posMap);
    });
  }

  void _selectVideo(String videoId) {
    setState(() => _selectedVideoId = videoId);
    _prefs?.setString('yt_last_video_${widget.fonte.id}', videoId);
  }

  void _savePosition(String videoId, double seconds) {
    _savedPositions[videoId] = seconds;
    _prefs?.setDouble('yt_pos_$videoId', seconds);
  }

  Future<void> _onVideoEnded(YoutubeVideo atual, List<YoutubeVideo> videos) async {
    if (!atual.visto) {
      await _marcarVisto(atual, true);
    }
    if (!mounted) return;
    final idx = videos.indexWhere((v) => v.videoId == atual.videoId);
    final proximo = videos.where((v) => v.videoId != atual.videoId && !v.visto).firstOrNull ??
        (idx >= 0 && idx + 1 < videos.length ? videos[idx + 1] : null);
    if (proximo != null) {
      _selectVideo(proximo.videoId);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _container = ProviderScope.containerOf(context, listen: false);
  }

  @override
  void dispose() {
    _autoSyncTimer?.cancel();
    _autoSaveTimer?.cancel();
    if (_dirtyNotas && _currentVideo != null) {
      final container = _container!;
      unawaited(
        container
            .read(cerebroRepositoryProvider)
            .salvarNotasVideo(
              _currentVideo!.id,
              _videoNotasCtrl.text.trim(),
              prints: _prints.map((p) => p.storageId).toList(),
            )
            .then((_) => container.invalidate(todasAnotacoesFontesProvider))
            .catchError((_) {}),
      );
    }
    _videoNotasCtrl.dispose();
    super.dispose();
  }

  void _agendarAutoSave(YoutubeVideo v) {
    _autoSaveTimer?.cancel();
    setState(() {
      _dirtyNotas = true;
      _notasSalvas = false;
    });
    _autoSaveTimer = Timer(const Duration(milliseconds: 900), () {
      if (mounted) _salvarNotas(v);
    });
  }

  Future<void> _salvarNotas(YoutubeVideo v) async {
    _autoSaveTimer?.cancel();
    setState(() {
      _savingNotas = true;
      _notasSalvas = false;
    });
    try {
      await ref.read(cerebroRepositoryProvider).salvarNotasVideo(
        v.id,
        _videoNotasCtrl.text.trim(),
        prints: _prints.map((p) => p.storageId).toList(),
      );
      if (mounted) ref.invalidate(todasAnotacoesFontesProvider);
      if (mounted) {
        setState(() {
          _dirtyNotas = false;
          _notasSalvas = true;
        });
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(erroAmigavel(e))));
    } finally {
      if (mounted) setState(() => _savingNotas = false);
    }
  }

  Future<void> _adicionarPrint(YoutubeVideo v) async {
    final picked = await FilePicker.pickFile(type: FileType.image);
    if (picked == null) return;
    setState(() => _uploadingPrint = true);
    try {
      final bytes = await picked.readAsBytes();
      if (bytes.length > 10 * 1024 * 1024) throw Exception('Imagem maior que 10 MB.');
      final repo = ref.read(cerebroRepositoryProvider);
      final storageId = await repo.uploadArquivo(bytes, picked.name);
      final url = (await repo.arquivoUrl(storageId)) ?? '';
      final novos = [..._prints, YoutubePrint(storageId: storageId, url: url)];
      await repo.salvarNotasVideo(
        v.id,
        _videoNotasCtrl.text.trim(),
        prints: novos.map((p) => p.storageId).toList(),
      );
      if (mounted) {
        setState(() {
          _prints = novos;
          _notasSalvas = true;
        });
      }
      ref.invalidate(videosFonteProvider(widget.fonte.id));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(erroAmigavel(e))));
    } finally {
      if (mounted) setState(() => _uploadingPrint = false);
    }
  }

  Future<void> _removerPrint(YoutubeVideo v, int index) async {
    final novos = [..._prints]..removeAt(index);
    setState(() => _prints = novos);
    try {
      await ref.read(cerebroRepositoryProvider).salvarNotasVideo(
        v.id,
        _videoNotasCtrl.text.trim(),
        prints: novos.map((p) => p.storageId).toList(),
      );
      ref.invalidate(videosFonteProvider(widget.fonte.id));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(erroAmigavel(e))));
    }
  }

  void _abrirPrint(String url) {
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: const Color(0xFF0E1017),
        insetPadding: const EdgeInsets.all(20),
        child: Stack(
          children: [
            InteractiveViewer(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Image.network(url, fit: BoxFit.contain),
              ),
            ),
            Positioned(
              top: 8,
              right: 8,
              child: IconButton(
                style: IconButton.styleFrom(backgroundColor: Colors.black54, foregroundColor: Colors.white),
                icon: const Icon(Icons.close_rounded),
                onPressed: () => Navigator.of(ctx).pop(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _sincronizar({bool silencioso = false}) async {
    setState(() => _syncing = true);
    try {
      final res = await ref.read(cerebroRepositoryProvider).sincronizarYoutubeFonte(widget.fonte.id, resetChannel: !silencioso);
      ref.invalidate(videosFonteProvider(widget.fonte.id));
      invalidarConhecimento(ref);
      if (!silencioso && mounted && res['ok'] != true) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text((res['motivo'] as String?) ?? 'Não foi possível sincronizar o canal.')),
        );
      }
    } catch (e) {
      if (!silencioso && mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(erroAmigavel(e))));
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  Future<void> _buscarNoCanal(String canalId) async {
    final videoId = await abrirBuscaYoutubeSheet(
      context,
      fonteId: widget.fonte.id,
      canalId: canalId,
      canalNome: widget.fonte.nome,
    );
    if (videoId == null || !mounted) return;
    ref.invalidate(videosFonteProvider(widget.fonte.id));
    invalidarConhecimento(ref);
    setState(() {
      _filtroVideos = 'todos';
      _selectedVideoId = videoId;
    });
    _prefs?.setString('yt_last_video_${widget.fonte.id}', videoId);
  }

  Future<void> _marcarVisto(YoutubeVideo v, bool visto) async {
    await ref.read(cerebroRepositoryProvider).marcarVideoVisto(id: v.id, visto: visto);
    ref.invalidate(videosFonteProvider(widget.fonte.id));
    invalidarConhecimento(ref);
  }

  Future<void> _marcarIgnorado(YoutubeVideo v, bool ignorado, List<YoutubeVideo> videos) async {
    await ref.read(cerebroRepositoryProvider).marcarVideoVisto(id: v.id, ignorado: ignorado);
    if (ignorado && _selectedVideoId == v.videoId && mounted) {
      final proximo = videos.where((x) => x.videoId != v.videoId && !x.visto && !x.ignorado).firstOrNull ??
          videos.where((x) => x.videoId != v.videoId && !x.ignorado).firstOrNull;
      setState(() => _selectedVideoId = proximo?.videoId);
    }
    ref.invalidate(videosFonteProvider(widget.fonte.id));
    invalidarConhecimento(ref);
  }

  Future<void> _marcarTodosVistos() async {
    await ref.read(cerebroRepositoryProvider).marcarVideoVisto(fonteId: widget.fonte.id, todos: true);
    ref.invalidate(videosFonteProvider(widget.fonte.id));
    invalidarConhecimento(ref);
  }

  String _fmtData(DateTime? d) {
    if (d == null) return '';
    final l = d.toLocal();
    final dd = l.day.toString().padLeft(2, '0');
    final mm = l.month.toString().padLeft(2, '0');
    return '$dd/$mm/${l.year}';
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(videosFonteProvider(widget.fonte.id));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Vídeos do YouTube',
          style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700),
        ),
        if ((async.asData?.value.channelId ?? '').isNotEmpty) ...[
          const SizedBox(height: 10),
          Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => _buscarNoCanal(async.asData!.value.channelId!),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: const Color(0xFF12141C),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFEF4444).withValues(alpha: 0.4)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.search_rounded, color: kCerTextSec, size: 19),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Buscar um vídeo em ${widget.fonte.nome}...',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: kCerTextSec, fontSize: 13.5),
                      ),
                    ),
                    const Icon(Icons.play_circle_fill_rounded, color: Color(0xFFEF4444), size: 20),
                  ],
                ),
              ),
            ),
          ),
        ],
        const SizedBox(height: 10),
        async.when(
          loading: () => const Padding(
            padding: EdgeInsets.symmetric(vertical: 20),
            child: Center(child: CircularProgressIndicator(color: kCerPrimary)),
          ),
          error: (e, _) => Text(erroAmigavel(e), style: const TextStyle(color: kCerTextSec)),
          data: (payload) {
            if ((widget.fonte.link ?? '').trim().isEmpty && payload.videos.isEmpty) {
              return const Text(
                'Adicione o link do canal do YouTube acima e salve para acompanhar os novos vídeos.',
                style: TextStyle(color: kCerTextSec),
              );
            }
            if (payload.videos.isEmpty) {
              return const Text(
                'Nenhum vídeo encontrado ainda. Clique em "Sincronizar" ou verifique o link do canal.',
                style: TextStyle(color: kCerTextSec),
              );
            }
            final videos = payload.videos;
            final naoVistos = videos.where((v) => !v.visto && !v.ignorado).length;
            final selecionado = _selectedVideoId != null
                ? videos.where((v) => v.videoId == _selectedVideoId).firstOrNull ?? videos.first
                : (_savedLastVideoId != null ? videos.where((v) => v.videoId == _savedLastVideoId && !v.ignorado).firstOrNull : null) ??
                    videos.where((v) => !v.visto && !v.ignorado).firstOrNull ??
                    videos.where((v) => !v.ignorado).firstOrNull ??
                    videos.first;
            if (_notesVideoId != selecionado.id) {
              _notesVideoId = selecionado.id;
              _currentVideo = selecionado;
              _videoNotasCtrl.text = selecionado.notas ?? '';
              _prints = List<YoutubePrint>.from(selecionado.prints);
              _dirtyNotas = false;
              _notasSalvas = false;
            } else {
              _currentVideo = selecionado;
            }

            final playerCard = CerCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  YoutubeEmbedPlayer(
                    videoId: selecionado.videoId,
                    initialPositionSeconds: _savedPositions[selecionado.videoId] ?? 0,
                    onPositionChanged: (sec) => _savePosition(selecionado.videoId, sec),
                    onEnded: () => _onVideoEnded(selecionado, videos),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          selecionado.titulo,
                          style: const TextStyle(color: Colors.white, fontSize: 14.5, fontWeight: FontWeight.w700),
                        ),
                      ),
                      if (!selecionado.visto)
                        TextButton.icon(
                          onPressed: () => _marcarVisto(selecionado, true),
                          icon: const Icon(Icons.check_circle_outline_rounded, size: 17),
                          label: const Text('Marcar visto'),
                        )
                      else
                        TextButton.icon(
                          onPressed: () => _marcarVisto(selecionado, false),
                          icon: const Icon(Icons.visibility_rounded, size: 17, color: kCerTextSec),
                          label: const Text('Visto', style: TextStyle(color: kCerTextSec)),
                        ),
                      TextButton.icon(
                        onPressed: () => _marcarIgnorado(selecionado, !selecionado.ignorado, videos),
                        icon: Icon(
                          selecionado.ignorado ? Icons.restore_rounded : Icons.visibility_off_outlined,
                          size: 16,
                          color: selecionado.ignorado ? kCerPrimary : kCerTextSec,
                        ),
                        label: Text(
                          selecionado.ignorado ? 'Restaurar' : 'Não quero ver',
                          style: TextStyle(
                            color: selecionado.ignorado ? kCerPrimary : kCerTextSec,
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );

            Widget buildNotesCard({required bool wide}) => CerCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.edit_note_rounded, color: kCerPrimary, size: 20),
                      const SizedBox(width: 6),
                      const Expanded(
                        child: Text(
                          'Anotações do vídeo',
                          style: TextStyle(color: Colors.white, fontSize: 14.5, fontWeight: FontWeight.w700),
                        ),
                      ),
                      if (_savingNotas)
                        const Padding(
                          padding: EdgeInsets.only(right: 6),
                          child: Text(
                            'Salvando...',
                            style: TextStyle(color: kCerTextSec, fontSize: 12, fontWeight: FontWeight.w600),
                          ),
                        )
                      else if (_notasSalvas)
                        const Padding(
                          padding: EdgeInsets.only(right: 6),
                          child: Text(
                            'Salvo automático ✓',
                            style: TextStyle(color: Colors.greenAccent, fontSize: 12, fontWeight: FontWeight.w600),
                          ),
                        ),
                      IconButton(
                        tooltip: _uploadingPrint ? 'Enviando print...' : 'Adicionar print',
                        visualDensity: VisualDensity.compact,
                        onPressed: _uploadingPrint ? null : () => _adicionarPrint(selecionado),
                        icon: _uploadingPrint
                            ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: kCerPrimary))
                            : const Icon(Icons.add_photo_alternate_rounded, color: kCerPrimary, size: 18),
                      ),
                      IconButton(
                        tooltip: 'Virar Tarefa na Zona de Ação',
                        visualDensity: VisualDensity.compact,
                        onPressed: () => abrirVirarTarefaDialog(
                          context,
                          ref,
                          tituloInicial: 'Aplicar: ${selecionado.titulo}',
                          primeiroPassoInicial: _videoNotasCtrl.text.trim().isNotEmpty
                              ? _videoNotasCtrl.text.trim()
                              : selecionado.link,
                        ),
                        icon: const Icon(Icons.add_task_rounded, color: kCerPrimary, size: 18),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _videoNotasCtrl,
                    onChanged: (_) => _agendarAutoSave(selecionado),
                    minLines: wide ? 10 : 4,
                    maxLines: wide ? 14 : 8,
                    style: const TextStyle(color: Colors.white, fontSize: 13.5, height: 1.45),
                    decoration: InputDecoration(
                      hintText: 'Anote insights, timestamps e ideias enquanto assiste (salva automaticamente)...',
                      hintStyle: const TextStyle(color: kCerTextSec, fontSize: 13),
                      filled: true,
                      fillColor: const Color(0xFF0E1017),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(color: kCerPrimary),
                      ),
                    ),
                  ),
                  if (_prints.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (var i = 0; i < _prints.length; i++)
                          Stack(
                            clipBehavior: Clip.none,
                            children: [
                              InkWell(
                                onTap: () => _abrirPrint(_prints[i].url),
                                borderRadius: BorderRadius.circular(8),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: Image.network(
                                    _prints[i].url,
                                    width: 92,
                                    height: 58,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, _, _) => Container(
                                      width: 92,
                                      height: 58,
                                      color: Colors.white10,
                                      child: const Icon(Icons.broken_image_rounded, color: kCerTextSec, size: 18),
                                    ),
                                  ),
                                ),
                              ),
                              Positioned(
                                top: -6,
                                right: -6,
                                child: InkWell(
                                  onTap: () => _removerPrint(selecionado, i),
                                  child: Container(
                                    width: 20,
                                    height: 20,
                                    decoration: const BoxDecoration(color: Color(0xFFEF4444), shape: BoxShape.circle),
                                    child: const Icon(Icons.close_rounded, size: 13, color: Colors.white),
                                  ),
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            );

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                LayoutBuilder(
                  builder: (context, constraints) {
                    final wide = constraints.maxWidth >= 820;
                    if (wide) {
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(flex: 3, child: playerCard),
                          const SizedBox(width: 14),
                          Expanded(flex: 2, child: buildNotesCard(wide: true)),
                        ],
                      );
                    }
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        playerCard,
                        const SizedBox(height: 12),
                        buildNotesCard(wide: false),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 16),
                Builder(
                  builder: (context) {
                    final vistosCount = videos.where((v) => v.visto && !v.ignorado).length;
                    final ignoradosCount = videos.where((v) => v.ignorado).length;
                    final ativosCount = videos.length - ignoradosCount;
                    final filtrados = switch (_filtroVideos) {
                      'nao_vistos' => videos.where((v) => !v.visto && !v.ignorado).toList(),
                      'vistos' => videos.where((v) => v.visto && !v.ignorado).toList(),
                      'ignorados' => videos.where((v) => v.ignorado).toList(),
                      _ => videos.where((v) => !v.ignorado).toList(),
                    };
                    final comAnotacoes = videos.where((v) => (v.notas ?? '').trim().isNotEmpty || v.prints.isNotEmpty).toList();

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                _FilterChip(
                                  label: 'Não vistos ($naoVistos)',
                                  selected: _filtroVideos == 'nao_vistos',
                                  onTap: () => setState(() => _filtroVideos = 'nao_vistos'),
                                ),
                                _FilterChip(
                                  label: 'Já vistos ($vistosCount)',
                                  selected: _filtroVideos == 'vistos',
                                  onTap: () => setState(() => _filtroVideos = 'vistos'),
                                ),
                                _FilterChip(
                                  label: 'Todos ($ativosCount)',
                                  selected: _filtroVideos == 'todos',
                                  onTap: () => setState(() => _filtroVideos = 'todos'),
                                ),
                                if (ignoradosCount > 0)
                                  _FilterChip(
                                    label: 'Dispensados ($ignoradosCount)',
                                    selected: _filtroVideos == 'ignorados',
                                    onTap: () => setState(() => _filtroVideos = 'ignorados'),
                                  ),
                              ],
                            ),
                            if (naoVistos > 0)
                              TextButton(
                                onPressed: _marcarTodosVistos,
                                child: const Text('Marcar todos como vistos'),
                              ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        if (filtrados.isEmpty)
                          CerCard(
                            child: Row(
                              children: [
                                const Icon(Icons.check_circle_outline_rounded, color: kCerPrimary, size: 22),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    _filtroVideos == 'nao_vistos'
                                        ? 'Você já assistiu todos os vídeos sincronizados deste canal!'
                                        : 'Nenhum vídeo encontrado neste filtro.',
                                    style: const TextStyle(color: kCerTextSec, fontSize: 13),
                                  ),
                                ),
                                if (_filtroVideos == 'nao_vistos' && vistosCount > 0)
                                  TextButton(
                                    onPressed: () => setState(() => _filtroVideos = 'vistos'),
                                    child: const Text('Ver já vistos'),
                                  ),
                              ],
                            ),
                          )
                        else
                          LayoutBuilder(
                            builder: (context, constraints) {
                              final w = constraints.maxWidth;
                              final cols = w >= 1200
                                  ? 5
                                  : (w >= 900 ? 4 : (w >= 600 ? 3 : 2));
                              const spacing = 10.0;
                              final cardW = (w - spacing * (cols - 1)) / cols;
                              return Wrap(
                                spacing: spacing,
                                runSpacing: spacing,
                                children: [
                                  for (final v in filtrados)
                                    SizedBox(
                                      width: cardW,
                                      child: _VideoGridCard(
                                        video: v,
                                        selected: v.videoId == selecionado.videoId,
                                        dataFmt: _fmtData(v.publishedAt),
                                        onTap: () => _selectVideo(v.videoId),
                                        onToggleVisto: () => _marcarVisto(v, !v.visto),
                                        onToggleIgnorado: () => _marcarIgnorado(v, !v.ignorado, videos),
                                      ),
                                    ),
                                ],
                              );
                            },
                          ),
                        const SizedBox(height: 20),
                        Row(
                          children: [
                            const Icon(Icons.notes_rounded, color: kCerPrimary, size: 20),
                            const SizedBox(width: 6),
                            Text(
                              'Minhas anotações dos vídeos (${comAnotacoes.length})',
                              style: const TextStyle(color: Colors.white, fontSize: 15.5, fontWeight: FontWeight.w700),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        if (comAnotacoes.isEmpty)
                          const CerCard(
                            child: Text(
                              'Nenhuma anotação ou print salvo nos vídeos ainda. Escreva no campo ao lado do player para salvar automaticamente.',
                              style: TextStyle(color: kCerTextSec, fontSize: 13),
                            ),
                          )
                        else
                          for (final v in comAnotacoes)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: CerCard(
                                onTap: () => _selectVideo(v.videoId),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        if (v.thumbnail != null)
                                          ClipRRect(
                                            borderRadius: BorderRadius.circular(6),
                                            child: Image.network(
                                              v.thumbnail!,
                                              width: 64,
                                              height: 36,
                                              fit: BoxFit.cover,
                                              errorBuilder: (_, _, _) => const SizedBox(width: 64, height: 36),
                                            ),
                                          ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                v.titulo,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.w700),
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                [
                                                  _fmtData(v.publishedAt),
                                                  if ((v.notas ?? '').trim().isNotEmpty) '📝 Com anotações',
                                                  if (v.prints.isNotEmpty) '🖼️ ${v.prints.length} print${v.prints.length > 1 ? 's' : ''}',
                                                ].where((s) => s.isNotEmpty).join(' · '),
                                                style: const TextStyle(color: kCerTextSec, fontSize: 11.5),
                                              ),
                                            ],
                                          ),
                                        ),
                                        if (v.videoId == selecionado.videoId)
                                          const Text(
                                            '▶ Ativo',
                                            style: TextStyle(color: kCerPrimary, fontSize: 11.5, fontWeight: FontWeight.w700),
                                          ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                      ],
                    );
                  },
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _VideoGridCard extends StatelessWidget {
  final YoutubeVideo video;
  final bool selected;
  final String dataFmt;
  final VoidCallback onTap;
  final VoidCallback onToggleVisto;
  final VoidCallback onToggleIgnorado;

  const _VideoGridCard({
    required this.video,
    required this.selected,
    required this.dataFmt,
    required this.onTap,
    required this.onToggleVisto,
    required this.onToggleIgnorado,
  });

  @override
  Widget build(BuildContext context) {
    final temNotas = (video.notas ?? '').trim().isNotEmpty || video.prints.isNotEmpty;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(11),
        child: Container(
          decoration: BoxDecoration(
            color: const Color(0xFF141722),
            borderRadius: BorderRadius.circular(11),
            border: Border.all(
              color: selected
                  ? kCerPrimary
                  : (!video.visto && !video.ignorado)
                      ? const Color(0xFFEF4444).withValues(alpha: 0.35)
                      : Colors.white.withValues(alpha: 0.08),
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (video.thumbnail != null)
                Stack(
                  children: [
                    ClipRRect(
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(10)),
                      child: AspectRatio(
                        aspectRatio: 16 / 9,
                        child: Image.network(
                          video.thumbnail!,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => Container(color: Colors.black26),
                        ),
                      ),
                    ),
                    if (!video.visto && !video.ignorado)
                      Positioned(
                        top: 6,
                        left: 6,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEF4444),
                            borderRadius: BorderRadius.circular(5),
                          ),
                          child: const Text(
                            'NOVO',
                            style: TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w800),
                          ),
                        ),
                      ),
                    if (selected)
                      Positioned(
                        top: 6,
                        right: 6,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: kCerPrimary,
                            borderRadius: BorderRadius.circular(5),
                          ),
                          child: const Text(
                            '▶ Reproduzindo',
                            style: TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w800),
                          ),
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
                      style: TextStyle(
                        color: video.visto || video.ignorado ? Colors.white70 : Colors.white,
                        fontSize: 12,
                        fontWeight: video.visto || video.ignorado ? FontWeight.w500 : FontWeight.w700,
                        height: 1.25,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            dataFmt,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: kCerTextSec, fontSize: 10.5),
                          ),
                        ),
                        if (temNotas) ...[
                          const Icon(Icons.edit_note_rounded, color: kCerPrimary, size: 14),
                          const SizedBox(width: 4),
                        ],
                        Tooltip(
                          message: video.ignorado ? 'Restaurar vídeo' : 'Não quero ver este vídeo',
                          child: InkWell(
                            onTap: onToggleIgnorado,
                            borderRadius: BorderRadius.circular(99),
                            child: Padding(
                              padding: const EdgeInsets.all(2),
                              child: Icon(
                                video.ignorado ? Icons.restore_rounded : Icons.visibility_off_outlined,
                                color: video.ignorado ? kCerPrimary : kCerTextSec,
                                size: 16,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 2),
                        Tooltip(
                          message: video.visto ? 'Marcar como não visto' : 'Marcar como visto',
                          child: InkWell(
                            onTap: onToggleVisto,
                            borderRadius: BorderRadius.circular(99),
                            child: Padding(
                              padding: const EdgeInsets.all(2),
                              child: Icon(
                                video.visto ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                                color: video.visto ? Colors.greenAccent : kCerTextSec,
                                size: 17,
                              ),
                            ),
                          ),
                        ),
                      ],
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

class _TodasAnotacoesFontesCard extends ConsumerStatefulWidget {
  final List<Fonte> fontes;
  final String busca;
  final Future<void> Function(String fonteId) onAbrirFonte;

  const _TodasAnotacoesFontesCard({
    required this.fontes,
    required this.busca,
    required this.onAbrirFonte,
  });

  @override
  ConsumerState<_TodasAnotacoesFontesCard> createState() => _TodasAnotacoesFontesCardState();
}

class _TodasAnotacoesFontesCardState extends ConsumerState<_TodasAnotacoesFontesCard> {
  final Set<String> _expandidos = {};
  String _filtro = 'todas'; // todas | pendentes | aplicadas

  Future<void> _alternarAplicada(String id, bool aplicada) async {
    try {
      await ref.read(cerebroRepositoryProvider).marcarNotaAplicada(id, aplicada);
      ref.invalidate(todasAnotacoesFontesProvider);
    } catch (e) {
      if (mounted) showCerSnack(context, erroAmigavel(e), erro: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final asyncVideos = ref.watch(todasAnotacoesFontesProvider);
    final videoItems = asyncVideos.asData?.value ?? const <Map<String, dynamic>>[];

    final q = widget.busca.trim().toLowerCase();
    final comConteudo = videoItems.where((v) {
      final n = '${v['notas'] ?? ''}'.trim();
      final prints = (v['prints'] as List?) ?? const [];
      if (n.isEmpty && prints.isEmpty) return false;
      if (q.isEmpty) return true;
      final titulo = '${v['titulo'] ?? ''}'.toLowerCase();
      final fonteNome = '${v['fonteNome'] ?? ''}'.toLowerCase();
      return titulo.contains(q) || fonteNome.contains(q) || n.toLowerCase().contains(q);
    }).toList();

    final aplicadasCount = comConteudo.where((v) => v['aplicada'] == true).length;
    final pendentesCount = comConteudo.length - aplicadasCount;
    final notasVideos = comConteudo.where((v) {
      final ap = v['aplicada'] == true;
      return switch (_filtro) {
        'pendentes' => !ap,
        'aplicadas' => ap,
        _ => true,
      };
    }).toList();
    final totalAnotacoes = notasVideos.length;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: kCerSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: kCerPrimary.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: kCerPrimary.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.notes_rounded, color: kCerPrimary, size: 19),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Todas as Anotações',
                      style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800),
                    ),
                    Text(
                      'Anotações dos vídeos reunidas independente da fonte',
                      style: TextStyle(color: kCerTextSec, fontSize: 12),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: kCerPrimary.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: kCerPrimary.withValues(alpha: 0.35)),
                ),
                child: Text(
                  '$totalAnotacoes',
                  style: const TextStyle(color: kCerPrimary, fontSize: 12, fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _FilterChip(
                label: 'Todas (${comConteudo.length})',
                selected: _filtro == 'todas',
                onTap: () => setState(() => _filtro = 'todas'),
              ),
              _FilterChip(
                label: 'Pendentes ($pendentesCount)',
                selected: _filtro == 'pendentes',
                onTap: () => setState(() => _filtro = 'pendentes'),
              ),
              _FilterChip(
                label: 'Aplicadas ($aplicadasCount)',
                selected: _filtro == 'aplicadas',
                onTap: () => setState(() => _filtro = 'aplicadas'),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (asyncVideos.isLoading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Center(child: CircularProgressIndicator(color: kCerPrimary)),
            )
          else if (totalAnotacoes == 0)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Text(
                'Nenhuma anotação de vídeo encontrada ainda. Abra um vídeo e adicione suas anotações.',
                style: TextStyle(color: kCerTextSec, fontSize: 13),
              ),
            )
          else
            Column(
              children: [
                for (final v in notasVideos)
                  _itemAnotacao(
                    id: '${v['_id'] ?? v['id'] ?? ''}',
                    fonteNome: '${v['fonteNome'] ?? 'Fonte'}',
                    subtitulo: '${v['titulo'] ?? 'Vídeo'}',
                    texto: '${v['notas'] ?? ''}'.trim(),
                    printsCount: ((v['prints'] as List?) ?? const []).length,
                    aplicada: v['aplicada'] == true,
                    onAbrir: () => widget.onAbrirFonte('${v['fonteId'] ?? ''}'),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _itemAnotacao({
    required String id,
    required String fonteNome,
    required String subtitulo,
    required String texto,
    required int printsCount,
    required bool aplicada,
    required VoidCallback onAbrir,
  }) {
    final aberto = _expandidos.contains(id);
    const verde = Color(0xFF34D399);
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: kCerSurfaceAlt,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: aplicada ? verde.withValues(alpha: 0.5) : kCerBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => setState(() => aberto ? _expandidos.remove(id) : _expandidos.add(id)),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  const Icon(Icons.play_circle_outline_rounded, size: 15, color: kCerPrimary),
                  const SizedBox(width: 6),
                  Text(fonteNome, style: const TextStyle(color: kCerPrimary, fontSize: 12, fontWeight: FontWeight.w800)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      subtitulo,
                      style: const TextStyle(color: kCerTextSec, fontSize: 12),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (printsCount > 0) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: kCerPrimary.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '$printsCount print${printsCount == 1 ? '' : 's'}',
                        style: const TextStyle(color: kCerPrimary, fontSize: 10.5, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                  if (aplicada) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: verde.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Text(
                        'Aplicada ✓',
                        style: TextStyle(color: verde, fontSize: 10.5, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                  const SizedBox(width: 4),
                  Icon(aberto ? Icons.expand_less_rounded : Icons.expand_more_rounded, color: kCerTextSec, size: 20),
                ],
              ),
            ),
          ),
          if (aberto)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (texto.isNotEmpty)
                    SelectableText(
                      texto,
                      style: const TextStyle(color: Colors.white70, fontSize: 13, height: 1.45),
                    ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Switch(
                        value: aplicada,
                        activeThumbColor: verde,
                        onChanged: id.isEmpty ? null : (v) => _alternarAplicada(id, v),
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          aplicada ? 'Aplicada' : 'Marcar como aplicada',
                          style: TextStyle(color: aplicada ? verde : kCerTextSec, fontSize: 13, fontWeight: FontWeight.w600),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: onAbrir,
                        icon: const Icon(Icons.open_in_new_rounded, size: 15),
                        label: const Text('Abrir fonte'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
