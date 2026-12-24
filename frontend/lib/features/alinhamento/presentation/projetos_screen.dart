import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/alinhamento_repository.dart';
import '../data/projeto.dart';
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'planos_screen.dart';
import 'coerencia_widgets.dart';
import 'execucao_widgets.dart' show kCorFoco;
import 'widgets/matriz_diferenciacao_dialog.dart';
import 'package:flow_os/core/widgets/flow_error_view.dart';

/// Alterna entre Metas e Projetos dentro da mesma aba (resultados × planos de ação).
class MetasProjetosSwitch extends StatelessWidget {
  final bool projetos;
  const MetasProjetosSwitch({super.key, required this.projetos});

  @override
  Widget build(BuildContext context) => SegmentedButton<bool>(
    segments: const [
      ButtonSegment(value: false, label: Text('🎯 Metas')),
      ButtonSegment(value: true, label: Text('📁 Projetos')),
    ],
    selected: {projetos},
    showSelectedIcon: false,
    onSelectionChanged: (s) {
      if (s.first != projetos) context.go(s.first ? '/alinhamento/projetos' : '/alinhamento/metas-planner');
    },
  );
}

/// Projetos / Planos de ação: execução organizada, com tarefas vitais, metas e vitórias.
class ProjetosScreen extends ConsumerStatefulWidget {
  const ProjetosScreen({super.key});

  @override
  ConsumerState<ProjetosScreen> createState() => _ProjetosScreenState();
}

class _ProjetosScreenState extends ConsumerState<ProjetosScreen> {
  String _filtro = 'ativos'; // ativos | todos | concluidos

  @override
  Widget build(BuildContext context) {
    final dados = ref.watch(projetosProvider);
    return AlnScaffold(
      backgroundColor: kAlnBackground,
      bottomNavigationBar: const AlnBottomNav(index: 2),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text('Projetos', style: alnText(20, weight: FontWeight.w800, spacing: -0.4)),
        actions: [
          IconButton(
            tooltip: 'Matriz de Diferenciação Estratégica (QQPC)',
            icon: const Text('💎', style: TextStyle(fontSize: 18)),
            onPressed: () => abrirMatrizDiferenciacaoDialog(context),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: kAlnPrimary,
        foregroundColor: Colors.white,
        onPressed: () async {
          await context.push('/alinhamento/projetos/novo');
          ref.invalidate(projetosProvider);
        },
        icon: const Icon(Icons.create_new_folder_rounded),
        label: Text('Novo projeto', style: alnText(14, weight: FontWeight.w700)),
      ),
      body: dados.when(
        loading: () => const Center(child: CircularProgressIndicator(color: kAlnPrimary)),
        error: (e, _) => FlowErrorView(error: e, onRetry: () => ref.invalidate(projetosProvider)),
        data: (d) {
          final lista =
              d.projetos.where((p) {
                if (_filtro == 'ativos') {
                  return p.status != StatusProjeto.concluido && p.status != StatusProjeto.cancelado;
                }
                if (_filtro == 'concluidos') return p.status == StatusProjeto.concluido;
                return true;
              }).toList()..sort((a, b) {
                int peso(Projeto p) => p.prioridade == null ? 3 : p.prioridade!.index;
                if (a.foco != b.foco) return a.foco ? -1 : 1;
                final c = peso(a).compareTo(peso(b));
                return c != 0 ? c : (a.stats.diasRestantes ?? 99999).compareTo(b.stats.diasRestantes ?? 99999);
              });
          final ativos = d.projetos.where((p) => p.status.ativo).length;
          final concluidos = d.projetos.where((p) => p.status == StatusProjeto.concluido).length;
          final atrasados = d.projetos.where((p) => p.stats.atrasado).length;
          final vitorias = d.projetos.fold<int>(0, (a, p) => a + p.stats.totalVitorias);
          return RefreshIndicator(
            color: kAlnPrimary,
            onRefresh: () async => ref.invalidate(projetosProvider),
            child: ListView(
              padding: const EdgeInsets.only(bottom: 96),
              children: [
                AlnCentro(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Center(child: MetasProjetosSwitch(projetos: true)),
                      const SizedBox(height: 16),
                      const FocoAgoraPainel(),
                      const SizedBox(height: 16),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          _kpi('Em execução', '$ativos', kAlnPrimary),
                          _kpi('Concluídos', '$concluidos', const Color(0xFF10B981)),
                          _kpi(
                            'Estimativa vencida',
                            '$atrasados',
                            atrasados > 0 ? const Color(0xFFF87171) : kAlnTextSec,
                          ),
                          _kpi('Vitórias', '$vitorias', kAlnGold),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 6,
                        children: [
                          for (final (k, l) in const [
                            ('ativos', 'Ativos'),
                            ('todos', 'Todos'),
                            ('concluidos', 'Concluídos'),
                          ])
                            ChoiceChip(
                              selected: _filtro == k,
                              onSelected: (_) => setState(() => _filtro = k),
                              label: Text(l),
                              labelStyle: alnText(
                                12,
                                weight: FontWeight.w600,
                                color: _filtro == k ? Colors.white : kAlnTextSec,
                              ),
                              selectedColor: kAlnPrimary.withValues(alpha: 0.35),
                              backgroundColor: kAlnSurface,
                              side: BorderSide(color: _filtro == k ? kAlnPrimary : kAlnBorder),
                              showCheckmark: false,
                            ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      if (lista.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 32),
                          child: Center(
                            child: Text(
                              d.projetos.isEmpty
                                  ? 'Projetos transformam metas em execução: tarefas vitais, sprints e vitórias.'
                                  : 'Nenhum projeto com esse filtro.',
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
                              for (final p in lista)
                                SizedBox(
                                  width: w,
                                  child: _ProjetoCard(p: p),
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

  Widget _kpi(String label, String valor, Color cor) => Container(
    width: 140,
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
          style: alnText(19, weight: FontWeight.w900, color: cor),
        ),
        Text(label, style: alnText(11, color: kAlnTextSec)),
      ],
    ),
  );
}

class _ProjetoCard extends ConsumerWidget {
  final Projeto p;
  const _ProjetoCard({required this.p});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = p.stats;
    final cor = p.status == StatusProjeto.concluido ? const Color(0xFF10B981) : coerenciaColor(s.progresso);
    return Opacity(
      opacity: p.status == StatusProjeto.cancelado || p.status == StatusProjeto.pausado ? 0.6 : 1,
      child: Material(
        color: kAlnSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: s.atrasado ? const Color(0x66F87171) : kAlnBorder),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () async {
            await context.push('/alinhamento/projetos/${p.id}');
            ref.invalidate(projetosProvider);
          },
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(p.icone ?? p.tipo.emoji, style: const TextStyle(fontSize: 22)),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(p.titulo, style: alnText(15.5, weight: FontWeight.w800)),
                    ),
                    if (p.prioridade != null) Text(p.prioridade!.emoji),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    if (p.foco) const AlnPill(label: '🎯 Em foco', color: kCorFoco),
                    AlnPill(label: '${p.status.emoji} ${p.status.label}', color: cor),
                    AlnPill(label: p.tipo.label, color: kAlnTextSec),
                    AlnPill(label: s.deadline, color: s.atrasado ? const Color(0xFFF87171) : kAlnTextSec),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(99),
                        child: LinearProgressIndicator(
                          value: s.progresso / 100,
                          minHeight: 6,
                          backgroundColor: kAlnBorder,
                          valueColor: AlwaysStoppedAnimation(cor),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${s.progresso}%',
                      style: alnText(12, weight: FontWeight.w900, color: cor),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  [
                    '✅ ${s.tarefasFeitas}/${s.totalTarefas} tarefas',
                    if (s.mediaMetas != null) '🎯 metas ${s.mediaMetas}%',
                    if (s.totalVitorias > 0) '🏅 ${s.totalVitorias}',
                    if (s.semanaAtual != null && s.semanas != null) 'semana ${s.semanaAtual}/${s.semanas}',
                    if ((p.responsavel ?? '').isNotEmpty) '👤 ${p.responsavel}',
                    if (p.sonhoTitulo != null) '${p.sonhoIcone ?? '🚀'} ${p.sonhoTitulo}',
                  ].join(' · '),
                  style: alnText(11.5, color: kAlnTextSec),
                ),
                if (p.status.ativo) ...[
                  const SizedBox(height: 6),
                  Text(
                    s.proximaAcao == null ? '⚠️ Sem próxima ação' : '➡️ ${s.proximaAcao!.titulo}',
                    style: alnText(12, weight: FontWeight.w600, color: s.proximaAcao == null ? kCorFoco : Colors.white),
                  ),
                  for (final a in s.alertas.where((a) => !a.startsWith('⚠️ Sem próxima')).take(2))
                    Text(a, style: alnText(11.5, color: kCorFoco)),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
