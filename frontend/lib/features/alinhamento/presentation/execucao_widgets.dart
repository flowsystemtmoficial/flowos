import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/alinhamento_repository.dart';
import '../data/execucao.dart';
import '../data/projeto.dart';
import '../data/tarefa_vital.dart' show fmtDuracao;
import '../data/visao.dart' show toApiDate;
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'coerencia_widgets.dart';
import 'package:flow_os/core/widgets/flow_error_view.dart';

// Planejamento & Execução de Batalhas Vitais: peças compartilhadas entre Hoje, Tarefas,
// Projetos e Revisão semanal.

const kCorFoco = Color(0xFFF5B942);
const _vermelho = Color(0xFFF87171);
const _verde = Color(0xFF10B981);

/// Recarrega tudo que depende da execução (após concluir tarefas, mudar foco etc.).
void invalidarExecucao(WidgetRef ref) {
  ref.invalidate(painelExecucaoProvider);
  ref.invalidate(tarefasVitaisProvider);
  ref.invalidate(projetosProvider);
  ref.invalidate(hojeProvider);
}

/// Depois de vencer uma tarefa vital: "Isso foi uma vitória? O que funcionou?".
/// Com projeto → vitória do projeto; sem projeto → conquista da jornada.
Future<void> perguntarVitoria(
  BuildContext context,
  WidgetRef ref, {
  required String titulo,
  String? projectId,
  String? visionId,
  String? identityId,
}) async {
  final ctrl = TextEditingController();
  final registrar = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: kAlnSurfaceAlt,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (ctx) => Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + MediaQuery.of(ctx).viewInsets.bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('⚔️ Batalha vencida!', style: alnText(18, weight: FontWeight.w900)),
          const SizedBox(height: 4),
          Text(titulo, style: alnText(14, color: kAlnTextSec)),
          const SizedBox(height: 14),
          Text('Isso foi uma vitória? O que funcionou?', style: alnText(14, weight: FontWeight.w700)),
          const SizedBox(height: 8),
          TextField(
            controller: ctrl,
            autofocus: true,
            minLines: 2,
            maxLines: 5,
            textCapitalization: TextCapitalization.sentences,
            style: alnText(14),
            decoration: alnInputDecoration(hint: 'Ex: blocar 2h sem celular funcionou'),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Agora não')),
              const Spacer(),
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: _verde),
                onPressed: () => Navigator.pop(ctx, true),
                icon: const Text('🏅'),
                label: Text(projectId != null ? 'Registrar vitória' : 'Registrar conquista'),
              ),
            ],
          ),
        ],
      ),
    ),
  );
  if (registrar != true || !context.mounted) return;
  final repo = ref.read(alinhamentoRepositoryProvider);
  try {
    if (projectId != null) {
      await repo.addProjetoItem(projectId, TipoItemProjeto.vitoria, {'titulo': titulo, 'texto': ctrl.text.trim()});
      ref.invalidate(projetoProvider(projectId));
    } else {
      await repo.addRegistro(
        'conquista',
        {'titulo': titulo, 'oQueFuncionou': ctrl.text.trim()},
        identityId: identityId,
        visionId: visionId,
      );
      ref.invalidate(conquistasProvider);
    }
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('🏅 Vitória registrada.')));
    }
  } catch (e) {
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
  }
}

/// Marca/desmarca uma tarefa única e, se foi uma vital vencida, pergunta pela vitória.
Future<void> concluirTarefa(
  BuildContext context,
  WidgetRef ref, {
  required String id,
  required bool feito,
  required bool vital,
  required String titulo,
  String? projectId,
  String? visionId,
  String? identityId,
}) async {
  try {
    await ref.read(alinhamentoRepositoryProvider).marcarHoje(id, feito);
  } catch (e) {
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    return;
  }
  invalidarExecucao(ref);
  if (feito && vital && context.mounted) {
    await perguntarVitoria(
      context,
      ref,
      titulo: titulo,
      projectId: projectId,
      visionId: visionId,
      identityId: identityId,
    );
  }
}

/// Carga do dia: hábitos + tarefas planejadas × capacidade.
class CargaDiaCard extends StatelessWidget {
  final CargaDia carga;
  const CargaDiaCard({super.key, required this.carga});

  @override
  Widget build(BuildContext context) {
    final c = carga;
    final cap = c.capacidadeMin;
    final pct = cap == null || cap == 0 ? null : (c.totalMin / cap).clamp(0.0, 1.0);
    final cor = c.acima ? _vermelho : (c.usoPct != null && c.usoPct! >= 85 ? kCorFoco : _verde);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: c.acima ? _vermelho.withValues(alpha: 0.5) : kAlnBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '⏳ CARGA DO DIA',
                  style: alnText(11, weight: FontWeight.w900, color: cor, spacing: 1.2),
                ),
              ),
              Text(
                cap == null ? fmtDuracao(c.totalMin) : '${fmtDuracao(c.totalMin)} / ${fmtDuracao(cap)}',
                style: alnText(20, weight: FontWeight.w900, color: cor, spacing: -0.4),
              ),
            ],
          ),
          if (pct != null) ...[
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: pct,
                minHeight: 6,
                backgroundColor: kAlnBorder,
                valueColor: AlwaysStoppedAnimation(cor),
              ),
            ),
          ],
          const SizedBox(height: 8),
          Text(
            [
              '🔁 Hábitos ${fmtDuracao(c.habitosMin)}',
              '⚔️ Tarefas ${fmtDuracao(c.tarefasMin)}',
              if (c.semEstimativa > 0) '${c.semEstimativa} sem tempo esperado',
            ].join(' · '),
            style: alnText(12, color: kAlnTextSec),
          ),
          if (c.mensagem != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: (c.acima ? _vermelho : kAlnTextSec).withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                c.mensagem!,
                style: alnText(12, weight: FontWeight.w600, color: c.acima ? _vermelho : kAlnTextSec),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Projetos em foco (próxima ação + batalhas) e alertas de projetos parados.
class PlanoBatalhaCard extends ConsumerWidget {
  final PainelExecucao painel;
  const PlanoBatalhaCard({super.key, required this.painel});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final foco = painel.projetosFoco;
    final alertasFora = painel.alertas.where((a) => !a.foco).toList();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: kCorFoco.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: kCorFoco.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '🎯 PLANO DE BATALHA',
                  style: alnText(11, weight: FontWeight.w900, color: kCorFoco, spacing: 1.2),
                ),
              ),
              Text(
                '${foco.length}/3 em foco',
                style: alnText(12, weight: FontWeight.w800, color: kCorFoco),
              ),
            ],
          ),
          const SizedBox(height: 4),
          if (foco.isEmpty)
            Text(
              painel.ativos.isEmpty
                  ? 'Nenhum projeto ativo. Crie um projeto e defina suas batalhas vitais.'
                  : 'Escolha até 3 projetos em foco (na revisão semanal ou na página do projeto).',
              style: alnText(12.5, color: kAlnTextSec),
            ),
          for (final p in foco) ...[const SizedBox(height: 10), _ProjetoFoco(p: p)],
          if (alertasFora.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              'FORA DO FOCO',
              style: alnText(10, weight: FontWeight.w900, color: kAlnTextSec, spacing: 1.1),
            ),
            for (final a in alertasFora.take(3))
              InkWell(
                onTap: () async {
                  await context.push('/alinhamento/projetos/${a.projetoId}');
                  invalidarExecucao(ref);
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Text(
                    '${a.icone ?? '📁'} ${a.titulo} — ${a.alertas.first}',
                    style: alnText(12.5, color: kAlnTextSec),
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _ProjetoFoco extends ConsumerWidget {
  final ProjetoExecucao p;
  const _ProjetoFoco({required this.p});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cor = p.parado ? _vermelho : coerenciaColor(p.progresso);
    return Material(
      color: kAlnSurface,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () async {
          await context.push('/alinhamento/projetos/${p.id}');
          invalidarExecucao(ref);
        },
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(p.icone ?? TipoProjeto.fromApi(p.tipo).emoji, style: const TextStyle(fontSize: 18)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(p.titulo, style: alnText(14, weight: FontWeight.w800)),
                  ),
                  Text(
                    '${p.progresso}%',
                    style: alnText(12.5, weight: FontWeight.w900, color: cor),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(
                  value: p.progresso / 100,
                  minHeight: 5,
                  backgroundColor: kAlnBorder,
                  valueColor: AlwaysStoppedAnimation(cor),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                p.proximaAcao == null
                    ? '⚠️ Sem próxima ação'
                    : '➡️ Próxima ação: ${p.proximaAcao!.titulo}'
                          '${p.proximaAcao!.prazo != null ? ' · ${dataLonga(p.proximaAcao!.prazo!)}' : ''}',
                style: alnText(12.5, weight: FontWeight.w600, color: p.proximaAcao == null ? kCorFoco : Colors.white),
              ),
              for (final b in p.batalhas.take(3))
                Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Text(
                    '⚔️ ${b.titulo} · ${b.progresso}% · ${b.status}',
                    style: alnText(11.5, color: b.parada ? _vermelho : kAlnTextSec),
                  ),
                ),
              for (final a in p.alertas.where((a) => !a.startsWith('⚠️ Sem próxima')))
                Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Text(
                    a,
                    style: alnText(11.5, weight: FontWeight.w600, color: kCorFoco),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Bloco da tela Hoje: plano de batalha + carga do dia.
class ExecucaoHoje extends ConsumerWidget {
  const ExecucaoHoje({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final painel = ref.watch(painelExecucaoProvider).value;
    if (painel == null) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 18),
        CargaDiaCard(carga: painel.carga),
        const SizedBox(height: 12),
        PlanoBatalhaCard(painel: painel),
      ],
    );
  }
}

/// Liga/desliga o foco de um projeto (máx. 3).
Future<void> alternarFocoProjeto(BuildContext context, WidgetRef ref, String projetoId, bool foco) async {
  try {
    await ref.read(alinhamentoRepositoryProvider).updateProjeto(projetoId, {'foco': foco});
  } catch (e) {
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
  }
  ref.invalidate(projetoProvider(projetoId));
  invalidarExecucao(ref);
}

/// Revisão semanal → Plano de batalha: escolher até 3 projetos em foco, pausar de propósito
/// o que não avança agora e já distribuir as tarefas da próxima semana.
class PlanoBatalhaRevisao extends ConsumerWidget {
  /// Prazo padrão das tarefas criadas aqui (fim da próxima semana).
  final DateTime prazoSemana;
  const PlanoBatalhaRevisao({super.key, required this.prazoSemana});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dados = ref.watch(painelExecucaoProvider);
    return dados.when(
      loading: () => const Padding(
        padding: EdgeInsets.all(16),
        child: Center(child: CircularProgressIndicator(color: kAlnPrimary)),
      ),
      error: (e, _) => FlowErrorView(error: e, onRetry: () => ref.invalidate(painelExecucaoProvider), compact: true),
      data: (painel) {
        final ativos = [...painel.ativos]..sort((a, b) => (b.foco ? 1 : 0) - (a.foco ? 1 : 0));
        final emFoco = ativos.where((p) => p.foco).length;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Quais projetos avançam na próxima semana? Escolha até 3 em foco. O que não cabe agora, '
              'pause de propósito — parado por escolha não é abandono.',
              style: alnText(13, color: kAlnTextSec).copyWith(height: 1.45),
            ),
            const SizedBox(height: 6),
            Text(
              '$emFoco/3 em foco',
              style: alnText(12.5, weight: FontWeight.w800, color: kCorFoco),
            ),
            const SizedBox(height: 10),
            if (ativos.isEmpty) Text('Nenhum projeto ativo.', style: alnText(13, color: kAlnTextSec)),
            for (final p in ativos)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
                  decoration: BoxDecoration(
                    color: kAlnSurface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: p.foco ? kCorFoco.withValues(alpha: 0.5) : kAlnBorder),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(p.icone ?? TipoProjeto.fromApi(p.tipo).emoji, style: const TextStyle(fontSize: 18)),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(p.titulo, style: alnText(14, weight: FontWeight.w800)),
                          ),
                          Text(
                            '${p.progresso}%',
                            style: alnText(12, weight: FontWeight.w800, color: kAlnTextSec),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        p.proximaAcao == null ? '⚠️ Sem próxima ação' : '➡️ ${p.proximaAcao!.titulo}',
                        style: alnText(12.5, color: p.proximaAcao == null ? kCorFoco : kAlnTextSec),
                      ),
                      for (final a in p.alertas.where((a) => !a.startsWith('⚠️ Sem próxima')))
                        Text(a, style: alnText(12, color: kCorFoco)),
                      Wrap(
                        spacing: 6,
                        children: [
                          FilterChip(
                            selected: p.foco,
                            label: const Text('🎯 Em foco'),
                            labelStyle: alnText(12, weight: FontWeight.w700),
                            selectedColor: kCorFoco.withValues(alpha: 0.3),
                            backgroundColor: kAlnSurfaceAlt,
                            showCheckmark: false,
                            onSelected: (v) => alternarFocoProjeto(context, ref, p.id, v),
                          ),
                          ActionChip(
                            label: const Text('⏸️ Pausar de propósito'),
                            labelStyle: alnText(12, color: kAlnTextSec),
                            backgroundColor: kAlnSurfaceAlt,
                            onPressed: () async {
                              try {
                                await ref.read(alinhamentoRepositoryProvider).updateProjeto(p.id, {
                                  'status': StatusProjeto.pausado.api,
                                  'foco': false,
                                });
                              } catch (e) {
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
                                }
                              }
                              invalidarExecucao(ref);
                            },
                          ),
                        ],
                      ),
                      if (p.foco)
                        AlnAddField(
                          hint: 'Tarefa da semana (prazo ${dataLonga(prazoSemana)})',
                          onAdd: (txt) async {
                            try {
                              await ref.read(alinhamentoRepositoryProvider).criarTarefa({
                                'titulo': txt,
                                'vital': true,
                                'projectId': p.id,
                                'dataPrevista': toApiDate(prazoSemana),
                              });
                            } catch (e) {
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
                              }
                            }
                            invalidarExecucao(ref);
                          },
                        ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
