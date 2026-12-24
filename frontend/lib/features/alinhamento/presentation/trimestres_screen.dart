import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/alinhamento_repository.dart';
import '../data/vida.dart';
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'piramide_screen.dart' show corScore;
import 'package:flow_os/core/widgets/flow_error_view.dart';

const _rosa = Color(0xFFFDA4AF);

const _fases = {
  'planejamento': ('🧭', 'Planejamento', Color(0xFFF43F5E)),
  'execucao': ('✅', 'Execução', Color(0xFF10B981)),
  'revisao': ('🔎', 'Revisão', Color(0xFF38BDF8)),
  'encerrado': ('🏁', 'Encerrado', Color(0xFFA1A1AA)),
};

String _ddmm(DateTime d) => '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';

/// Histórico de Trimestres: visão estratégica de todos os ciclos de 12 semanas
/// (equivalente à tela Histórico de Dias, um nível acima).
class TrimestresScreen extends ConsumerWidget {
  const TrimestresScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(ciclosProvider);
    return AlnScaffold(
      backgroundColor: kAlnBackground,
      bottomNavigationBar: const AlnBottomNav(index: AlnBottomNav.revisao),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text('🎯 Histórico de Trimestres', style: alnText(18, weight: FontWeight.w800)),
        actions: [
          TextButton.icon(
            onPressed: () => context.push('/alinhamento/trimestre/revisao'),
            icon: const Icon(Icons.rate_review_rounded, color: Colors.amberAccent, size: 17),
            label: Text('Atual', style: alnText(13, color: Colors.amberAccent, weight: FontWeight.w800)),
          ),
          IconButton(
            tooltip: 'Novo ciclo de 12 semanas',
            icon: const Icon(Icons.add_circle_outline_rounded, color: Colors.white),
            onPressed: () => context.push('/alinhamento/ciclos'),
          ),
        ],
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator(color: kAlnPrimary)),
        error: (e, _) => FlowErrorView(error: e, onRetry: () => ref.invalidate(ciclosProvider)),
        data: (ciclos) => RefreshIndicator(
          color: kAlnPrimary,
          onRefresh: () async => ref.invalidate(ciclosProvider),
          child: ciclos.isEmpty ? const _SemCiclos() : _Conteudo(ciclos: ciclos),
        ),
      ),
    );
  }
}

class _SemCiclos extends StatelessWidget {
  const _SemCiclos();

  @override
  Widget build(BuildContext context) => ListView(
    physics: const AlwaysScrollableScrollPhysics(),
    padding: const EdgeInsets.all(32),
    children: [
      const SizedBox(height: 80),
      const Center(child: Text('🎯', style: TextStyle(fontSize: 48))),
      const SizedBox(height: 12),
      Text(
        'Nenhum trimestre ainda',
        textAlign: TextAlign.center,
        style: alnText(17, weight: FontWeight.w800),
      ),
      const SizedBox(height: 6),
      Text(
        'Cada trimestre é um ciclo de 12 semanas com foco, metas e revisão. Crie o primeiro para ver a evolução aqui.',
        textAlign: TextAlign.center,
        style: alnText(13, color: kAlnTextSec),
      ),
      const SizedBox(height: 18),
      Center(
        child: FilledButton(
          onPressed: () => context.push('/alinhamento/ciclos'),
          child: const Text('Criar um ciclo de 12 semanas'),
        ),
      ),
    ],
  );
}

class _Conteudo extends StatelessWidget {
  final List<Ciclo> ciclos;
  const _Conteudo({required this.ciclos});

  @override
  Widget build(BuildContext context) {
    final lista = [...ciclos]..sort((a, b) => b.inicio.compareTo(a.inicio));
    final porAno = <int, List<Ciclo>>{};
    for (final c in lista) {
      porAno.putIfAbsent(c.inicio.year, () => []).add(c);
    }
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
      children: [
        _Painel(ciclos: lista),
        for (final e in porAno.entries) ...[
          Padding(
            padding: const EdgeInsets.only(top: 14, bottom: 8),
            child: Text(
              '${e.key} · ${e.value.length} trimestre(s)',
              style: alnText(13, weight: FontWeight.w700, color: _rosa),
            ),
          ),
          LayoutBuilder(
            builder: (context, constraints) {
              final w = constraints.maxWidth;
              final cols = w >= 1050 ? 3 : (w >= 680 ? 2 : 1);
              const gap = 10.0;
              final cardW = cols == 1 ? w : (w - gap * (cols - 1)) / cols;
              return Wrap(
                spacing: gap,
                runSpacing: 4,
                children: [
                  for (final c in e.value)
                    SizedBox(
                      width: cardW,
                      child: _TrimestreLinha(c: c),
                    ),
                ],
              );
            },
          ),
        ],
      ],
    );
  }
}

/// KPIs + barras de score por trimestre.
class _Painel extends StatelessWidget {
  final List<Ciclo> ciclos;
  const _Painel({required this.ciclos});

  @override
  Widget build(BuildContext context) {
    final comScore = ciclos.where((c) => c.scoreMedio != null).toList();
    final comNota = ciclos.where((c) => c.nota != null).toList();
    final scoreMedio = comScore.isEmpty
        ? null
        : (comScore.map((c) => c.scoreMedio!).reduce((a, b) => a + b) / comScore.length).round();
    final notaMedia = comNota.isEmpty ? null : comNota.map((c) => c.nota!).reduce((a, b) => a + b) / comNota.length;
    final noAlvo = ciclos.fold<int>(0, (s, c) => s + c.semanasNoAlvo);
    final encerrados = ciclos.where((c) => c.status == 'encerrado').length;
    final cronologico = ciclos.reversed.toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, c) {
            final cols = c.maxWidth >= 720 ? 4 : 2;
            const gap = 10.0;
            final w = (c.maxWidth - gap * (cols - 1)) / cols;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                _KpiTile(
                  width: w,
                  emoji: '🏆',
                  label: 'Score Médio',
                  value: scoreMedio == null ? '—' : '$scoreMedio',
                  sub: 'Média dos trimestres',
                  color: corScore(scoreMedio),
                ),
                _KpiTile(
                  width: w,
                  emoji: '🎯',
                  label: 'Semanas no Alvo',
                  value: '$noAlvo',
                  sub: 'de ${ciclos.length * 12} semanas',
                  color: const Color(0xFF22D3EE),
                ),
                _KpiTile(
                  width: w,
                  emoji: '⭐',
                  label: 'Nota Média',
                  value: notaMedia == null ? '—' : notaMedia.toStringAsFixed(1),
                  sub: 'Auto-avaliação 1–10',
                  color: const Color(0xFFF5B82E),
                ),
                _KpiTile(
                  width: w,
                  emoji: '🏁',
                  label: 'Trimestres',
                  value: '${ciclos.length}',
                  sub: '$encerrados encerrado(s)',
                  color: _rosa,
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: kAlnSurface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: kAlnBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('📈 Score por trimestre', style: alnText(13.5, weight: FontWeight.w800)),
              const SizedBox(height: 12),
              SizedBox(
                height: 120,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (final c in cronologico.length > 8 ? cronologico.sublist(cronologico.length - 8) : cronologico)
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: Tooltip(
                            message: '${c.titulo} · ${c.scoreMedio ?? '—'}',
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                Text(
                                  c.scoreMedio == null ? '' : '${c.scoreMedio}',
                                  style: alnText(10.5, weight: FontWeight.w700),
                                ),
                                const SizedBox(height: 2),
                                Container(
                                  height: 6 + 74 * ((c.scoreMedio ?? 0).clamp(0, 100) / 100),
                                  decoration: BoxDecoration(
                                    color: c.scoreMedio == null ? kAlnBorder : corScore(c.scoreMedio),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  _ddmm(c.inicio),
                                  style: alnText(10, color: kAlnTextSec),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _TrimestreLinha extends StatelessWidget {
  final Ciclo c;
  const _TrimestreLinha({required this.c});

  @override
  Widget build(BuildContext context) {
    final (emoji, rotulo, corFase) = _fases[c.fase] ?? _fases['execucao']!;
    final cor = c.scoreMedio != null ? corScore(c.scoreMedio) : corFase;
    final semana = c.semanaAtual.clamp(0, 12);
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => context.push('/alinhamento/trimestre/revisao?ciclo=${c.id}'),
      child: Container(
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        decoration: BoxDecoration(
          color: kAlnSurface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: cor.withValues(alpha: 0.5)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    c.titulo,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: alnText(14, weight: FontWeight.w800),
                  ),
                ),
                AlnPill(label: '$emoji $rotulo', color: corFase),
                if (c.scoreMedio != null) ...[
                  const SizedBox(width: 10),
                  Text('${c.scoreMedio}', style: alnText(18, weight: FontWeight.w900, color: cor)),
                ],
              ],
            ),
            const SizedBox(height: 2),
            Text(
              '${_ddmm(c.inicio)} → ${_ddmm(c.fim)}'
              '${c.ativo && c.diasRestantes > 0 ? ' · faltam ${c.diasRestantes} dias' : ''}',
              style: alnText(11.5, color: kAlnTextSec),
            ),
            if (c.visao != null && c.visao!.trim().isNotEmpty) ...[
              const SizedBox(height: 4),
              Text('🎯 ${c.visao}', maxLines: 2, overflow: TextOverflow.ellipsis, style: alnText(12)),
            ],
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: c.fase == 'encerrado' ? 1 : semana / 12,
                minHeight: 6,
                backgroundColor: kAlnBorder,
                valueColor: AlwaysStoppedAnimation(corFase),
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 12,
              children: [
                Text(
                  c.fase == 'encerrado' ? '12/12 semanas' : 'Semana $semana/12',
                  style: alnText(12),
                ),
                Text('🎯 ${c.semanasNoAlvo} no alvo', style: alnText(12)),
                if (c.nota != null) Text('⭐ ${c.nota}/10', style: alnText(12)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _KpiTile extends StatelessWidget {
  final double width;
  final String emoji;
  final String label;
  final String value;
  final String sub;
  final Color color;

  const _KpiTile({
    required this.width,
    required this.emoji,
    required this.label,
    required this.value,
    required this.sub,
    required this.color,
  });

  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    child: Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [color.withValues(alpha: 0.14), kAlnSurface],
        ),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: color.withValues(alpha: 0.32)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$emoji $label', style: alnText(11.5, color: kAlnTextSec, weight: FontWeight.w600)),
          const SizedBox(height: 6),
          Text(value, style: alnText(22, weight: FontWeight.w900, color: color)),
          const SizedBox(height: 2),
          Text(sub, style: alnText(10.5, color: kAlnTextSec), maxLines: 1, overflow: TextOverflow.ellipsis),
        ],
      ),
    ),
  );
}
