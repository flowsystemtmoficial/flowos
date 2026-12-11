import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/alinhamento_repository.dart';
import '../data/planner.dart';
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';

// Planner de Ação / Projetos ⚡
// Criar um plano de ação poderoso (OKR + 12 Semanas + SCRUM + PDCA + Gemba Kaizen + Kanban) e visualizar
// todos os planos, com o objetivo de ganhar maestria nos métodos ágeis e velocidade de execução.

const kCorPlanner = Color(0xFF22D3EE);

void invalidarPlanner(WidgetRef ref) {
  ref.invalidate(plannerProvider);
  ref.invalidate(planoAgilProvider);
  ref.invalidate(kaizensProvider);
}

BoxDecoration plannerCard({Color? borda}) => BoxDecoration(
  color: kAlnSurface,
  borderRadius: BorderRadius.circular(16),
  border: Border.all(color: borda ?? kAlnBorder),
);

Widget plannerBarra(int valor, Color cor, {double altura = 6}) => ClipRRect(
  borderRadius: BorderRadius.circular(4),
  child: LinearProgressIndicator(
    value: (valor.clamp(0, 100)) / 100,
    minHeight: altura,
    color: cor,
    backgroundColor: kAlnSurfaceAlt,
  ),
);

Color corPct(int? v) {
  if (v == null) return kAlnTextSec;
  if (v >= 85) return const Color(0xFF10B981);
  if (v >= 60) return kAlnGold;
  return const Color(0xFFF87171);
}

class PlannerScreen extends ConsumerWidget {
  const PlannerScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AlnScaffold(
      backgroundColor: kAlnBackground,
      bottomNavigationBar: const AlnBottomNav(index: AlnBottomNav.planner),
      body: ref
          .watch(plannerProvider)
          .when(
            loading: () => const Center(child: CircularProgressIndicator(color: kAlnPrimary)),
            error: (e, _) => Center(
              child: Text(e.toString(), style: alnText(13, color: kAlnTextSec)),
            ),
            data: (d) => RefreshIndicator(
              color: kAlnPrimary,
              onRefresh: () async => invalidarPlanner(ref),
              child: ListView(
                padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top + 16, bottom: 96),
                children: [
                  AlnCentro(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const AlnLinksRapidos(
                          links: [
                            ('🎯', 'Planner de Metas', '/alinhamento/metas-planner'),
                            ('📅', 'Planejamento Trimestral', '/alinhamento/trimestre'),
                            ('🏭', 'Gemba Kaizen', '/alinhamento/planner/kaizen'),
                          ],
                        ),
                        const SizedBox(height: 14),
                        const AlnLembretesCard(),
                        if (d.rituais.isNotEmpty) ...[_Rituais(d: d), const SizedBox(height: 14)],
                        Row(
                          children: [
                            Text('✅ Planos de Ação', style: alnText(17, weight: FontWeight.w800)),
                            const AlnInfo(
                              titulo: 'Plano poderoso',
                              texto:
                                  'Objetivo, resultados-chave (OKR), 12 semanas, backlog, Sprint 1 e o primeiro ciclo PDCA, '
                                  'tudo de uma vez. Para criar, abra o 🤖 Tri e escolha ⚡ Plano poderoso.',
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        if (d.planos.isEmpty)
                          Container(
                            padding: const EdgeInsets.all(18),
                            decoration: plannerCard(),
                            child: Text(
                              'Nenhum plano ativo. Abra o 🤖 Tri e escolha ⚡ Plano poderoso para criar o primeiro.',
                              style: alnText(13, color: kAlnTextSec),
                            ),
                          ),
                        for (final p in d.planos) ...[_PlanoCard(p: p), const SizedBox(height: 10)],
                        const SizedBox(height: 8),
                        AlnRecolhivel(
                          emoji: '🚀',
                          titulo: 'Velocidade de execução',
                          resumo:
                              '${d.velocidade.ganhoProdutividade >= 0 ? '+' : ''}${d.velocidade.ganhoProdutividade}% de produtividade',
                          children: [
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 12),
                              child: _Velocidade(d: d),
                            ),
                          ],
                        ),
                        AlnRecolhivel(
                          emoji: '🥋',
                          titulo: 'Maestria ágil',
                          resumo: '${d.maestriaAgil}% · OKR · 12 Semanas · SCRUM · PDCA · Kaizen',
                          children: [
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 12),
                              child: _Metodos(metodos: d.metodos),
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

class _Velocidade extends StatelessWidget {
  final PainelPlanner d;
  const _Velocidade({required this.d});

  @override
  Widget build(BuildContext context) {
    final v = d.velocidade;
    final maxPts = v.throughput.fold<int>(1, (m, s) => s.pontos > m ? s.pontos : m);
    final ganho = v.ganhoProdutividade;
    Widget kpi(String titulo, String valor, String sub, Color cor) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(titulo, style: alnText(11, color: kAlnTextSec)),
          const SizedBox(height: 2),
          Text(
            valor,
            style: alnText(20, weight: FontWeight.w900, color: cor),
          ),
          Text(sub, style: alnText(10.5, color: kAlnTextSec)),
        ],
      ),
    );
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: plannerCard(borda: kCorPlanner.withValues(alpha: 0.4)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('🚀 Velocidade de execução', style: alnText(15, weight: FontWeight.w700)),
              const Spacer(),
              Text(
                '${ganho >= 0 ? '+' : ''}$ganho%',
                style: alnText(
                  16,
                  weight: FontWeight.w900,
                  color: ganho >= 0 ? const Color(0xFF10B981) : const Color(0xFFF87171),
                ),
              ),
            ],
          ),
          Text(
            'produtividade: últimas 4 semanas × 4 anteriores (pontos entregues)',
            style: alnText(11, color: kAlnTextSec),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 64,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var i = 0; i < v.throughput.length; i++)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Text('${v.throughput[i].pontos}', style: alnText(9.5, color: kAlnTextSec)),
                          const SizedBox(height: 2),
                          Container(
                            height: 4 + 40 * v.throughput[i].pontos / maxPts,
                            decoration: BoxDecoration(
                              color: i == v.throughput.length - 1 ? kCorPlanner : kCorPlanner.withValues(alpha: 0.35),
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              kpi(
                'Execução semana',
                v.execucaoSemana == null ? '—' : '${v.execucaoSemana}%',
                'alvo 85%',
                corPct(v.execucaoSemana),
              ),
              kpi('Entregue', '${v.pontosSemana} pts', '${v.tarefasSemana} tarefa(s)/sem', Colors.white),
              kpi('Lead time', v.leadTime == null ? '—' : '${v.leadTime}d', 'criar → feito', Colors.white),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              kpi(
                'WIP',
                '${v.wip}/${v.wipLimite}',
                'em andamento',
                v.wip > v.wipLimite ? const Color(0xFFF87171) : Colors.white,
              ),
              kpi(
                'Velocidade',
                v.velocidadeSprint == null ? '—' : '${v.velocidadeSprint} pts',
                'média por sprint',
                Colors.white,
              ),
              kpi('Kaizen', '${v.minutosGanhos} min', 'ganhos/semana', const Color(0xFF10B981)),
            ],
          ),
        ],
      ),
    );
  }
}

class _Rituais extends StatelessWidget {
  final PainelPlanner d;
  const _Rituais({required this.d});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: plannerCard(borda: kAlnGold.withValues(alpha: 0.4)),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('🔔 Rituais ágeis pendentes', style: alnText(14, weight: FontWeight.w700)),
        const SizedBox(height: 8),
        for (final r in d.rituais)
          InkWell(
            onTap: r.rota == null ? null : () => context.push(r.rota!),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(r.emoji),
                  const SizedBox(width: 8),
                  Expanded(child: Text(r.texto, style: alnText(13))),
                  if (r.rota != null) const Icon(Icons.chevron_right_rounded, color: kAlnTextSec, size: 18),
                ],
              ),
            ),
          ),
      ],
    ),
  );
}

class _PlanoCard extends ConsumerWidget {
  final PlanoResumo p;
  const _PlanoCard({required this.p});

  Future<void> _confirmarExclusao(BuildContext context, WidgetRef ref) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kAlnSurface,
        title: Text('Excluir plano de ação', style: alnText(17, weight: FontWeight.w800)),
        content: Text(
          'Tem certeza que deseja excluir "${p.titulo}"? Esta ação não pode ser desfeita.',
          style: alnText(13.5, color: kAlnTextSec),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFEF4444)),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    try {
      await ref.read(alinhamentoRepositoryProvider).removeProjeto(p.id);
      invalidarPlanner(ref);
      ref.invalidate(projetosProvider);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Plano de ação excluído.'),
            backgroundColor: Color(0xFF10B981),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao excluir plano: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final total = p.totalTarefas;
    final fase = p.pdca == null ? null : kFasesPdca.where((f) => f.$1 == p.pdca!['fase']).firstOrNull;
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => context.push('/alinhamento/planner/${p.id}'),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: plannerCard(borda: p.foco ? kAlnGold.withValues(alpha: 0.5) : null),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(p.icone ?? '⚡', style: const TextStyle(fontSize: 22)),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(p.titulo, style: alnText(15, weight: FontWeight.w700)),
                      if (p.objetivo != null)
                        Text(
                          p.objetivo!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: alnText(12, color: kAlnTextSec),
                        ),
                    ],
                  ),
                ),
                if (p.semana > 0) AlnPill(label: 'Sem ${p.semana}/12', color: kCorPlanner),
                const SizedBox(width: 4),
                IconButton(
                  tooltip: 'Excluir plano de ação',
                  icon: const Icon(
                    Icons.delete_outline_rounded,
                    size: 18,
                    color: Color(0xFFF87171),
                  ),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                  onPressed: () => _confirmarExclusao(context, ref),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Text('🎯 OKR', style: alnText(12, color: kAlnTextSec)),
                const SizedBox(width: 8),
                Expanded(child: plannerBarra(p.okr ?? 0, corPct(p.okr))),
                const SizedBox(width: 8),
                Text(
                  p.okr == null ? 'sem KRs' : '${p.okr}%',
                  style: alnText(12, weight: FontWeight.w700, color: corPct(p.okr)),
                ),
              ],
            ),
            const SizedBox(height: 8),
            // Kanban em miniatura.
            if (total > 0)
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: SizedBox(
                  height: 8,
                  child: Row(
                    children: [
                      for (final (api, _, cor) in kColunas)
                        if ((p.kanban[api] ?? 0) > 0)
                          Expanded(
                            flex: p.kanban[api]!,
                            child: Container(color: Color(cor)),
                          ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 10,
              runSpacing: 4,
              children: [
                for (final (api, label, _) in kColunas)
                  Text('$label ${p.kanban[api] ?? 0}', style: alnText(11, color: kAlnTextSec)),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                if (p.focoTrimestre) _chip('📅 foco do trimestre nesta semana', const Color(0xFF2563EB)),
                if (p.sprint != null)
                  _chip('🏃 ${p.sprint!['titulo']} · ${p.sprint!['progresso'] ?? 0}%', kCorPlanner)
                else
                  _chip('🏃 sem sprint', kAlnTextSec),
                if (fase != null) _chip('🔄 ${p.pdca!['titulo']} · ${fase.$2}', Color(fase.$4)),
                if (p.execucaoSemana != null) _chip('🗓 ${p.execucaoSemana}% na semana', corPct(p.execucaoSemana)),
                if (p.confianca != null) _chip('💪 confiança ${p.confianca}/10', kAlnPrimary),
                if (p.diasRestantes != null)
                  _chip(
                    p.diasRestantes! >= 0 ? '⏱ ${p.diasRestantes} dias' : '🚨 ${-p.diasRestantes!} dias atrasado',
                    p.diasRestantes! >= 0 ? kAlnTextSec : const Color(0xFFF87171),
                  ),
                if (p.checkinPendente && p.krs > 0) _chip('🔔 check-in de KR', kAlnGold),
                if (p.wipEstourado) _chip('🌊 WIP estourado', const Color(0xFFF87171)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _chip(String t, Color c) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration: BoxDecoration(color: c.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(20)),
    child: Text(t, style: alnText(11.5, color: c == kAlnTextSec ? kAlnTextSec : Colors.white)),
  );
}

class _Metodos extends StatelessWidget {
  final List<MetodoAgil> metodos;
  const _Metodos({required this.metodos});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final col = c.maxWidth >= 620 ? 3 : 2;
      final w = (c.maxWidth - (col - 1) * 10) / col;
      return Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          for (final m in metodos)
            SizedBox(
              width: w,
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: plannerCard(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(m.emoji, style: const TextStyle(fontSize: 18)),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(m.titulo, style: alnText(13.5, weight: FontWeight.w700)),
                        ),
                        Text(
                          '${m.score}',
                          style: alnText(15, weight: FontWeight.w900, color: Color(kNiveisAgil[m.nivel]!.$3)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    plannerBarra(m.score, Color(kNiveisAgil[m.nivel]!.$3), altura: 5),
                    const SizedBox(height: 6),
                    Text(
                      '${kNiveisAgil[m.nivel]!.$1} ${kNiveisAgil[m.nivel]!.$2}',
                      style: alnText(11.5, weight: FontWeight.w600, color: Color(kNiveisAgil[m.nivel]!.$3)),
                    ),
                    const SizedBox(height: 2),
                    Text(m.detalhe, style: alnText(11, color: kAlnTextSec)),
                  ],
                ),
              ),
            ),
        ],
      );
    },
  );
}

// ── Wizard: Plano de ação poderoso ──
