import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/alinhamento_repository.dart';
import '../data/identidade.dart';
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'habval_widgets.dart';
import 'coerencia_widgets.dart';
import 'registros_widgets.dart' show kCorHabilidades;
import 'package:flow_os/core/widgets/flow_error_view.dart';

/// Habilidades Valiosas: o que você está aprendendo, quanto já consumiu e o XP de conhecimento.
class HabilidadesScreen extends ConsumerStatefulWidget {
  const HabilidadesScreen({super.key});

  @override
  ConsumerState<HabilidadesScreen> createState() => _HabilidadesScreenState();
}

class _HabilidadesScreenState extends ConsumerState<HabilidadesScreen> {
  StatusHabilidade? _status = StatusHabilidade.ativa;
  TipoSkill? _tipo;

  @override
  Widget build(BuildContext context) {
    final dados = ref.watch(habilidadesProvider);
    return AlnScaffold(
      backgroundColor: kAlnBackground,
      bottomNavigationBar: const AlnBottomNav(index: AlnBottomNav.zona),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text('Habilidades Valiosas', style: alnText(19, weight: FontWeight.w800, spacing: -0.4)),
      ),
      body: dados.when(
        loading: () => const Center(child: CircularProgressIndicator(color: kAlnPrimary)),
        error: (e, _) => FlowErrorView(error: e, onRetry: () => ref.invalidate(habilidadesProvider)),
        data: (d) {
          final lista =
              d.habilidades
                  .where((h) => (_status == null || h.status == _status) && (_tipo == null || h.tipo == _tipo))
                  .toList()
                ..sort((a, b) {
                  int peso(Habilidade h) => h.importancia == null ? 3 : h.importancia!.index;
                  final p = peso(a).compareTo(peso(b));
                  return p != 0 ? p : (b.stats?.xpConhecimento ?? 0).compareTo(a.stats?.xpConhecimento ?? 0);
                });
          final r = d.resumo;
          return RefreshIndicator(
            color: kAlnPrimary,
            onRefresh: () async => invalidarHabilidades(ref),
            child: ListView(
              padding: const EdgeInsets.only(bottom: 96),
              children: [
                AlnCentro(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const HabilidadesValiosasPainel(),
                      const SizedBox(height: 16),
                      _Resumo(
                        itens: [
                          ('Ativas', '${r['ativas'] ?? 0}/${r['total'] ?? 0}'),
                          ('XP de conhecimento', '${r['xpConhecimento'] ?? 0}'),
                          ('Livros lidos', '${r['livrosLidos'] ?? 0}/${r['totalLivros'] ?? 0}'),
                          ('Cursos concluídos', '${r['cursosConcluidos'] ?? 0}/${r['totalCursos'] ?? 0}'),
                          ('Mídia consumida', '${r['midiaConsumida'] ?? 0}/${r['totalMidia'] ?? 0}'),
                          ('Pesquisas', '${r['totalPesquisas'] ?? 0}'),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Wrap(
                        spacing: 6,
                        children: [
                          _filtro('Todas', _status == null, () => setState(() => _status = null)),
                          for (final s in StatusHabilidade.values)
                            _filtro(s.label, _status == s, () => setState(() => _status = s)),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        children: [
                          _filtro('Hard + Soft', _tipo == null, () => setState(() => _tipo = null)),
                          for (final t in TipoSkill.values)
                            _filtro('${t.emoji} ${t.label}', _tipo == t, () => setState(() => _tipo = t)),
                        ],
                      ),
                      const SizedBox(height: 16),
                      if (lista.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 32),
                          child: Center(
                            child: Text(
                              d.habilidades.isEmpty
                                  ? 'Qual habilidade, se dominada, mudaria o jogo para os seus sonhos?'
                                  : 'Nenhuma habilidade com esse filtro.',
                              textAlign: TextAlign.center,
                              style: alnText(14, color: kAlnTextSec),
                            ),
                          ),
                        ),
                      LayoutBuilder(
                        builder: (context, c) {
                          final cols = c.maxWidth >= 900 ? 3 : (c.maxWidth >= 600 ? 2 : 1);
                          const gap = 12.0;
                          final w = (c.maxWidth - gap * (cols - 1)) / cols;
                          return Wrap(
                            spacing: gap,
                            runSpacing: gap,
                            children: [
                              for (final h in lista)
                                SizedBox(
                                  width: w,
                                  child: _Card(h: h),
                                ),
                            ],
                          );
                        },
                      ),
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

  Widget _filtro(String label, bool sel, VoidCallback onTap) => ChoiceChip(
    selected: sel,
    onSelected: (_) => onTap(),
    label: Text(label),
    labelStyle: alnText(12, weight: FontWeight.w600, color: sel ? Colors.white : kAlnTextSec),
    selectedColor: kAlnPrimary.withValues(alpha: 0.35),
    backgroundColor: kAlnSurface,
    side: BorderSide(color: sel ? kAlnPrimary : kAlnBorder),
    showCheckmark: false,
  );
}

class _Resumo extends StatelessWidget {
  final List<(String, String)> itens;
  const _Resumo({required this.itens});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final cols = c.maxWidth >= 760 ? 6 : (c.maxWidth >= 460 ? 3 : 2);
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
                    style: alnText(17, weight: FontWeight.w900, color: kCorHabilidades),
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

class _Card extends ConsumerWidget {
  final Habilidade h;
  const _Card({required this.h});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = h.stats;
    final pct = s?.progressoConsumo;
    return Material(
      color: kAlnSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: kAlnBorder),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () async {
          await context.push('/alinhamento/habilidades/${h.id}');
          ref.invalidate(habilidadesProvider);
        },
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(switch (h.status) {
                    StatusHabilidade.ativa => '📚',
                    StatusHabilidade.pausada => '⏸️',
                    StatusHabilidade.dominada => '🎓',
                  }, style: const TextStyle(fontSize: 20)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(h.nome, style: alnText(16, weight: FontWeight.w800)),
                  ),
                  if (h.importancia != null) Text(h.importancia!.emoji),
                ],
              ),
              if ((h.proposito ?? '').isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  h.proposito!,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: alnText(12.5, color: const Color(0xFFD1D5DB)).copyWith(fontStyle: FontStyle.italic),
                ),
              ],
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  if (h.tipo != null) AlnPill(label: '${h.tipo!.emoji} ${h.tipo!.label}', color: corTipoSkill(h.tipo)),
                  if (s != null) AlnPill(label: s.statusXp, color: kCorHabilidades),
                  if (s != null) AlnPill(label: s.statusConsumo, color: kAlnTextSec),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(99),
                      child: LinearProgressIndicator(
                        value: (pct ?? 0) / 100,
                        minHeight: 6,
                        backgroundColor: kAlnBorder,
                        valueColor: AlwaysStoppedAnimation(pct == null ? kAlnTextSec : coerenciaColor(pct)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(pct == null ? '—' : '$pct%', style: alnText(11.5, weight: FontWeight.w800)),
                ],
              ),
              const SizedBox(height: 8),
              if (s != null)
                Text(
                  [
                    '📚 ${s.livrosLidos}/${s.totalLivros}',
                    '🎓 ${s.cursosConcluidos}/${s.totalCursos}',
                    '🎧 ${s.midiaConsumida}/${s.totalMidia}',
                    '🔎 ${s.totalPesquisas}',
                    '🧙 ${s.totalExperts}',
                    '${s.xpConhecimento} XP',
                  ].join('  '),
                  style: alnText(11.5, color: kAlnTextSec),
                ),
              if (h.visaoTitulo != null || h.pilarTitulo != null || h.identidadeTitulo != null) ...[
                const SizedBox(height: 6),
                Text(
                  [
                    if (h.visaoTitulo != null) '${h.visaoIcone ?? '🚀'} ${h.visaoTitulo}',
                    if (h.pilarTitulo != null) '${h.pilarIcone ?? '🏛️'} ${h.pilarTitulo}',
                    if (h.identidadeTitulo != null) '${h.identidadeIcone ?? '🧬'} ${h.identidadeTitulo}',
                  ].join(' · '),
                  style: alnText(11.5, color: kAlnTextSec),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
