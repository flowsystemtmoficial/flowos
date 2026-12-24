import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/alinhamento_repository.dart';
import '../data/identidade.dart';
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'package:flow_os/core/widgets/flow_error_view.dart';

const _rosa = Color(0xFFE05A9A);
final _mesAno = DateFormat("MMMM 'de' yyyy", 'pt_BR');

/// Conquistas da Jornada: linha do tempo das vitórias, com o que funcionou e quanto custou.
class ConquistasScreen extends ConsumerStatefulWidget {
  const ConquistasScreen({super.key});

  @override
  ConsumerState<ConquistasScreen> createState() => _ConquistasScreenState();
}

class _ConquistasScreenState extends ConsumerState<ConquistasScreen> {
  bool? _marcos; // null = todas · true = só marcos · false = só conquistas
  String? _categoria;

  @override
  Widget build(BuildContext context) {
    final dados = ref.watch(conquistasProvider);
    return AlnScaffold(
      backgroundColor: kAlnBackground,
      bottomNavigationBar: const AlnBottomNav(index: AlnBottomNav.zona),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text('Conquistas da Jornada', style: alnText(19, weight: FontWeight.w800, spacing: -0.4)),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: kAlnPrimary,
        foregroundColor: Colors.white,
        onPressed: () async {
          await context.push('/alinhamento/conquistas/nova');
          ref.invalidate(conquistasProvider);
        },
        icon: const Icon(Icons.emoji_events_rounded),
        label: Text('Nova conquista', style: alnText(14, weight: FontWeight.w700)),
      ),
      body: dados.when(
        loading: () => const Center(child: CircularProgressIndicator(color: kAlnPrimary)),
        error: (e, _) => FlowErrorView(error: e, onRetry: () => ref.invalidate(conquistasProvider)),
        data: (d) {
          final lista = d.conquistas
              .where(
                (c) => (_marcos == null || c.marco == _marcos) && (_categoria == null || c.categoria == _categoria),
              )
              .toList();
          // Agrupa por mês (lista já vem da mais recente para a mais antiga).
          final grupos = <String, List<Conquista>>{};
          for (final c in lista) {
            final chave = c.data == null ? 'Sem data' : _capital(_mesAno.format(c.data!));
            grupos.putIfAbsent(chave, () => []).add(c);
          }
          return RefreshIndicator(
            color: kAlnPrimary,
            onRefresh: () async => ref.invalidate(conquistasProvider),
            child: ListView(
              padding: const EdgeInsets.only(bottom: 96),
              children: [
                AlnCentro(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _Resumo(d: d),
                      const SizedBox(height: 16),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            _filtro('Todas', _marcos == null, () => setState(() => _marcos = null)),
                            _filtro('🏅 Conquistas', _marcos == false, () => setState(() => _marcos = false)),
                            _filtro('🚩 Marcos', _marcos == true, () => setState(() => _marcos = true)),
                            const SizedBox(width: 8),
                            for (final cat in d.porCategoria)
                              _filtro(
                                '${cat.chave} (${cat.total})',
                                _categoria == cat.chave,
                                () => setState(() => _categoria = _categoria == cat.chave ? null : cat.chave),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                      if (lista.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 32),
                          child: Center(
                            child: Text(
                              d.conquistas.isEmpty
                                  ? 'Registre cada passo vencido. Olhar para trás é o que dá força para seguir.'
                                  : 'Nenhuma conquista com esses filtros.',
                              textAlign: TextAlign.center,
                              style: alnText(14, color: kAlnTextSec),
                            ),
                          ),
                        ),
                      for (final g in grupos.entries) ...[
                        Text(
                          g.key,
                          style: alnText(14, weight: FontWeight.w800, color: _rosa),
                        ),
                        const SizedBox(height: 10),
                        for (var i = 0; i < g.value.length; i++)
                          _ItemLinha(c: g.value[i], ultimo: i == g.value.length - 1),
                        const SizedBox(height: 18),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  static String _capital(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

  Widget _filtro(String label, bool sel, VoidCallback onTap) => Padding(
    padding: const EdgeInsets.only(right: 6),
    child: ChoiceChip(
      selected: sel,
      onSelected: (_) => onTap(),
      label: Text(label),
      labelStyle: alnText(12, weight: FontWeight.w600, color: sel ? Colors.white : kAlnTextSec),
      selectedColor: kAlnPrimary.withValues(alpha: 0.35),
      backgroundColor: kAlnSurface,
      side: BorderSide(color: sel ? kAlnPrimary : kAlnBorder),
      showCheckmark: false,
    ),
  );
}

class _Resumo extends StatelessWidget {
  final ConquistasDados d;
  const _Resumo({required this.d});

  @override
  Widget build(BuildContext context) {
    final itens = [
      ('🏅 Conquistas', '${d.totalConquistas}'),
      ('🚩 Marcos', '${d.marcos}'),
      ('Este ano', '${d.noAno}'),
      ('XP de conquistas', '${d.xpTotal}'),
      ('Média de dias até conquistar', d.mediaDiasJornada == null ? '—' : '${d.mediaDiasJornada}'),
    ];
    return LayoutBuilder(
      builder: (context, c) {
        final cols = c.maxWidth >= 760 ? 5 : (c.maxWidth >= 460 ? 3 : 2);
        const gap = 10.0;
        final w = (c.maxWidth - gap * (cols - 1)) / cols;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final (label, valor) in itens)
              Container(
                width: w,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: kAlnSurface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: kAlnBorder),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      valor,
                      style: alnText(19, weight: FontWeight.w900, color: _rosa),
                    ),
                    Text(label, style: alnText(11, color: kAlnTextSec)),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Item da linha do tempo: marcador + card da conquista.
class _ItemLinha extends ConsumerWidget {
  final Conquista c;
  final bool ultimo;
  const _ItemLinha({required this.c, required this.ultimo});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cor = c.marco ? kAlnGold : _rosa;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 34,
            child: Column(
              children: [
                Container(
                  width: 30,
                  height: 30,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: cor.withValues(alpha: 0.18),
                    shape: BoxShape.circle,
                    border: Border.all(color: cor),
                  ),
                  child: Text(c.marco ? '🚩' : '🏅', style: const TextStyle(fontSize: 14)),
                ),
                if (!ultimo) Expanded(child: Container(width: 2, color: kAlnBorder)),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Material(
                color: kAlnSurface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(color: c.marco ? kAlnGold.withValues(alpha: 0.4) : kAlnBorder),
                ),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () async {
                    await context.push('/alinhamento/conquistas/${c.id}');
                    ref.invalidate(conquistasProvider);
                  },
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(c.titulo, style: alnText(15, weight: FontWeight.w800)),
                            ),
                            if (c.xp != null)
                              Text(
                                '+${c.xp} XP',
                                style: alnText(11.5, weight: FontWeight.w800, color: kAlnGold),
                              ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          [
                            if (c.data != null) dataLonga(c.data!),
                            if (c.diasDesde != null) c.diasDesde == 0 ? 'hoje' : 'há ${c.diasDesde} dia(s)',
                            if (c.diasJornada != null) 'levou ${c.diasJornada} dia(s)',
                          ].join(' · '),
                          style: alnText(11.5, color: kAlnTextSec),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            if (c.marco) const AlnPill(label: 'Marco', color: kAlnGold),
                            if (c.dificuldade != null)
                              AlnPill(label: '${c.dificuldade!.emoji} ${c.dificuldade!.label}', color: kAlnTextSec),
                            if ((c.categoria ?? '').isNotEmpty) AlnPill(label: c.categoria!, color: kAlnTextSec),
                          ],
                        ),
                        if ((c.oQueFuncionou ?? '').isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Text(
                            'O que funcionou',
                            style: alnText(11, weight: FontWeight.w800, color: kAlnPrimary),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            c.oQueFuncionou!,
                            maxLines: 4,
                            overflow: TextOverflow.ellipsis,
                            style: alnText(13, color: const Color(0xFFD1D5DB)).copyWith(height: 1.4),
                          ),
                        ],
                        if (c.identidadeTitulo != null || c.visaoTitulo != null || c.metaTitulo != null) ...[
                          const SizedBox(height: 8),
                          Text(
                            [
                              if (c.identidadeTitulo != null) '${c.identidadeIcone ?? '🧬'} ${c.identidadeTitulo}',
                              if (c.visaoTitulo != null) '${c.visaoIcone ?? '✨'} ${c.visaoTitulo}',
                              if (c.metaTitulo != null) '🎯 ${c.metaTitulo}',
                            ].join(' · '),
                            style: alnText(11.5, color: kAlnTextSec),
                          ),
                        ],
                        if ((c.link ?? '').isNotEmpty)
                          Align(
                            alignment: Alignment.centerLeft,
                            child: TextButton.icon(
                              style: TextButton.styleFrom(padding: EdgeInsets.zero, foregroundColor: kAlnPrimary),
                              onPressed: () => launchUrl(Uri.parse(c.link!), mode: LaunchMode.externalApplication),
                              icon: const Icon(Icons.link_rounded, size: 16),
                              label: Text(
                                Uri.tryParse(c.link!)?.host ?? 'Abrir link',
                                style: alnText(12, weight: FontWeight.w700, color: kAlnPrimary),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
