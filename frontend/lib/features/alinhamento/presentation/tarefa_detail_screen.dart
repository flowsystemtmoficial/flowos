import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/alinhamento_repository.dart';
import '../data/identidade.dart' show StatusHabilidade;
import '../data/projeto.dart' show TipoProjeto;
import '../data/tarefa_vital.dart';
import '../data/triforce.dart' show TravaTarefa, EnergiaTarefa, kSugestaoTrava;
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'planos_screen.dart';
import 'habval_widgets.dart';
import 'rotina_widgets.dart';
import 'execucao_widgets.dart';
import 'tarefas_screen.dart' show kCorVital3;
import 'package:flow_os/core/widgets/flow_error_view.dart';

const _verde = Color(0xFF10B981);
const _vermelho = Color(0xFFF87171);

/// Página da Tarefa Vital: todas as propriedades, ações rápidas e métricas do conteúdo.
class TarefaDetailScreen extends ConsumerWidget {
  final String tarefaId;
  const TarefaDetailScreen({super.key, required this.tarefaId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dados = ref.watch(tarefasVitaisProvider);
    final t = dados.value?.porId(tarefaId);
    return Scaffold(
      backgroundColor: kAlnBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          if (t != null)
            IconButton(
              tooltip: 'Editar',
              icon: const Icon(Icons.edit_rounded),
              onPressed: () async {
                await context.push('/alinhamento/tarefas/$tarefaId/editar');
                ref.invalidate(tarefasVitaisProvider);
              },
            ),
        ],
      ),
      body: dados.when(
        loading: () => const Center(child: CircularProgressIndicator(color: kAlnPrimary)),
        error: (e, _) => FlowErrorView(error: e, onRetry: () => ref.invalidate(tarefasVitaisProvider)),
        data: (d) => t == null
            ? Center(
                child: Text('Tarefa não encontrada.', style: alnText(14, color: kAlnTextSec)),
              )
            : _Pagina(t: t),
      ),
    );
  }
}

class _Pagina extends ConsumerWidget {
  final TarefaVital t;
  const _Pagina({required this.t});

  Future<void> _run(BuildContext context, WidgetRef ref, Future<void> Function() fn) async {
    try {
      await fn();
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
    ref.invalidate(tarefasVitaisProvider);
  }

  Future<void> _atualizar(BuildContext context, WidgetRef ref, Map<String, dynamic> dados) =>
      _run(context, ref, () => ref.read(alinhamentoRepositoryProvider).updateRegistro('tarefa', t.id, dados));

  Future<T?> _escolher<T>(BuildContext context, List<T> valores, String Function(T) label, T? atual) =>
      showModalBottomSheet<T>(
        context: context,
        backgroundColor: kAlnSurfaceAlt,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
        builder: (ctx) => SafeArea(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final v in valores)
                  ListTile(
                    title: Text(label(v), style: alnText(14, weight: FontWeight.w600)),
                    selected: v == atual,
                    onTap: () => Navigator.pop(ctx, v),
                  ),
              ],
            ),
          ),
        ),
      );

  Future<void> _registrarTempo(BuildContext context, WidgetRef ref) async {
    final ctrl = TextEditingController();
    final min = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kAlnSurfaceAlt,
        title: Text('Registrar tempo', style: alnText(16, weight: FontWeight.w800)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Já gasto: ${fmtDuracao(t.minutos)}', style: alnText(13, color: kAlnTextSec)),
            const SizedBox(height: 10),
            TextField(
              controller: ctrl,
              autofocus: true,
              keyboardType: TextInputType.number,
              style: alnText(14),
              decoration: alnInputDecoration(label: 'Minutos a somar'),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              children: [
                for (final m in [15, 25, 30, 45, 60, 90])
                  ActionChip(label: Text('+$m'), onPressed: () => Navigator.pop(ctx, m)),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: kAlnPrimary),
            onPressed: () => Navigator.pop(ctx, int.tryParse(ctrl.text.trim())),
            child: const Text('Somar'),
          ),
        ],
      ),
    );
    if (min == null || min <= 0 || !context.mounted) return;
    await _atualizar(context, ref, {
      'minutos': t.minutos + min,
      if (t.status == StatusTarefa.aFazer) 'status': StatusTarefa.emAndamento.api,
    });
  }

  Future<void> _editarKpis(BuildContext context, WidgetRef ref, List<KpiDef> defs, String plataforma) async {
    final ctrls = {
      for (final k in defs)
        k.chave: TextEditingController(text: t.kpis[k.chave] == null ? '' : fmtNum(t.kpis[k.chave]!)),
    };
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kAlnSurfaceAlt,
        title: Text('Métricas & KPIs · $plataforma', style: alnText(16, weight: FontWeight.w800)),
        content: SizedBox(
          width: 420,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final k in defs)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: TextField(
                      controller: ctrls[k.chave],
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      style: alnText(14),
                      decoration: alnInputDecoration(label: k.pct ? '${k.label} (%)' : k.label),
                    ),
                  ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: kAlnPrimary),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Salvar'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    // Mantém as métricas de outra plataforma já registradas.
    final kpis = <String, dynamic>{...t.kpis};
    for (final k in defs) {
      final v = num.tryParse(ctrls[k.chave]!.text.trim().replaceAll(',', '.'));
      if (v == null) {
        kpis.remove(k.chave);
      } else {
        kpis[k.chave] = v;
      }
    }
    await _atualizar(context, ref, {'kpis': kpis});
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final corStatus = switch (t.status) {
      StatusTarefa.feito => _verde,
      StatusTarefa.cancelado => kAlnTextSec,
      StatusTarefa.emAndamento => kAlnPrimary,
      StatusTarefa.aguardando => kCorVital3,
      StatusTarefa.aFazer => kAlnTextSec,
    };
    final corPrazo = t.atrasada ? _vermelho : (t.feita ? _verde : kAlnTextSec);
    final defs = kpisPara(t.canalPlataforma, t.tipoConteudo);
    final plataforma = identical(defs, kKpisYoutube) ? 'YouTube' : 'Instagram';
    final tipoProjeto = t.projetoTipo == null ? null : TipoProjeto.fromApi(t.projetoTipo);

    return ListView(
      padding: const EdgeInsets.only(bottom: 60),
      children: [
        AlnCentro(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Checkbox(
                    value: t.feita,
                    activeColor: _verde,
                    side: const BorderSide(color: kAlnTextSec, width: 1.5),
                    onChanged: t.status == StatusTarefa.cancelado
                        ? null
                        : (v) => concluirTarefa(
                            context,
                            ref,
                            id: t.id,
                            feito: v == true,
                            vital: t.vital,
                            titulo: t.titulo,
                            projectId: t.projectId,
                            visionId: t.visionId,
                            identityId: t.identityId,
                          ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      t.titulo,
                      style: alnText(
                        24,
                        weight: FontWeight.w800,
                        spacing: -0.4,
                      ).copyWith(decoration: t.feita ? TextDecoration.lineThrough : null),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  ActionChip(
                    avatar: Text(t.status.emoji),
                    label: Text(t.status.label),
                    labelStyle: alnText(12, weight: FontWeight.w700, color: corStatus),
                    backgroundColor: kAlnSurface,
                    side: BorderSide(color: corStatus.withValues(alpha: 0.5)),
                    onPressed: () async {
                      final s = await _escolher(context, StatusTarefa.values, (s) => '${s.emoji} ${s.label}', t.status);
                      if (s != null && context.mounted) await _atualizar(context, ref, {'status': s.api});
                    },
                  ),
                  FilterChip(
                    selected: t.top3,
                    label: const Text('⭐ Vital 3'),
                    labelStyle: alnText(12, weight: FontWeight.w700),
                    selectedColor: kCorVital3.withValues(alpha: 0.3),
                    backgroundColor: kAlnSurface,
                    showCheckmark: false,
                    onSelected: (v) => _atualizar(context, ref, {'top3': v}),
                  ),
                  FilterChip(
                    selected: t.vital,
                    label: const Text('⚔️ Vital'),
                    labelStyle: alnText(12, weight: FontWeight.w700),
                    selectedColor: kAlnPrimary.withValues(alpha: 0.35),
                    backgroundColor: kAlnSurface,
                    showCheckmark: false,
                    onSelected: (v) => _atualizar(context, ref, {'vital': v}),
                  ),
                  if (t.evento) const AlnPill(label: '📅 Evento', color: kAlnPrimary),
                ],
              ),
              const SizedBox(height: 18),

              // ── Prazo ──
              _Card(
                titulo: 'PRAZO',
                cor: corPrazo,
                destaque: t.statusDeadline,
                children: [
                  _Prop('É evento?', t.evento ? 'Sim' : 'Não'),
                  _Prop('Data de início', _d(t.dataInicio)),
                  _Prop('Data prazo', _d(t.dataPrevista)),
                  _Prop('Data fim', _d(t.dataFim)),
                  _Prop(
                    'Dias restantes',
                    t.diasRestantes == null
                        ? '—'
                        : (t.diasRestantes! < 0 ? '${t.diasRestantes} (atrasada)' : '${t.diasRestantes}'),
                  ),
                  _Prop('Feito?', t.feita ? '✅ ${_d(t.feitaEm)}' : 'Não'),
                  _Prop('Data de criação', _d(t.criadaEm)),
                ],
              ),
              const SizedBox(height: 12),

              // ── Tempo ──
              _Card(
                titulo: 'TEMPO',
                cor: kAlnPrimary,
                destaque: t.statusTempo,
                acao: TextButton.icon(
                  onPressed: () => _registrarTempo(context, ref),
                  icon: const Icon(Icons.timer_outlined, size: 16),
                  label: const Text('Registrar tempo'),
                ),
                children: [
                  _Prop('Tempo esperado', t.tempoEsperado == null ? '—' : fmtDuracao(t.tempoEsperado!)),
                  _Prop('Tempo gasto (min)', '${t.minutos}'),
                  _Prop('Tempo gasto (h)', t.tempoGastoH.toStringAsFixed(2).replaceAll('.', ',')),
                  _Prop('Tempo gasto (h:min)', t.tempoGastoHMin),
                  _Prop('Bloco de tempo', t.bloco == null ? '—' : '${t.bloco!.emoji} ${t.bloco!.label}'),
                  _Prop('Horário', t.horario ?? '—'),
                  _Prop(
                    'Recorrência',
                    t.recorrencia == Recorrencia.nenhuma
                        ? 'Não se repete'
                        : '🔁 ${t.recorrencia.label}${t.recorrenciaIntervalo > 1 ? ' · a cada ${t.recorrenciaIntervalo} ${t.recorrencia.unidade}' : ''}',
                  ),
                  _Prop('Frequência', t.recorrencia == Recorrencia.nenhuma ? '—' : '${t.recorrenciaIntervalo}'),
                  _Prop('Próxima recorrência', _d(t.proximaRecorrencia)),
                ],
              ),
              const SizedBox(height: 12),

              // ── Anti-procrastinação & energia ──
              if (t.aberta) ...[
                _AntiProcrastinacao(t: t, atualizar: (dados) => _atualizar(context, ref, dados)),
                const SizedBox(height: 12),
                RitualTarefaSecao(
                  taskId: t.id,
                  titulo: t.titulo,
                  ritualId: t.ritualId,
                  atualizar: (dados) => _atualizar(context, ref, dados),
                ),
                const SizedBox(height: 12),
                if (t.trava != TravaTarefa.capacidade.api) ...[
                  HabilidadeExercitaSecao(skillId: t.skillId, atualizar: (dados) => _atualizar(context, ref, dados)),
                  const SizedBox(height: 12),
                ],
              ],

              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  icon: const Icon(Icons.edit_note_rounded, color: kCorPlanos),
                  label: const Text('📓 Registrar performance no diário'),
                  onPressed: () => context.push(
                    Uri(
                      path: '/alinhamento/diario/novo',
                      queryParameters: {'tarefa': t.id, 'titulo': t.titulo, 'projeto': ?t.projectId},
                    ).toString(),
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // ── Classificação ──
              _Card(
                titulo: 'CLASSIFICAÇÃO',
                cor: kAlnGold,
                children: [
                  _Prop('Tipo de tarefa', t.tipo == null ? '—' : '${t.tipo!.emoji} ${t.tipo!.label}'),
                  _Prop('Prioridade', t.prioridade == null ? '—' : '${t.prioridade!.emoji} ${t.prioridade!.label}'),
                  _Prop('Status da tarefa', '${t.status.emoji} ${t.status.label}'),
                  _Prop('Vital 3', t.top3 ? '⭐ Sim' : 'Não'),
                  _Prop(
                    'Vital',
                    !t.vital
                        ? 'Não'
                        : (t.vitalValida
                              ? '⚔️ Sim'
                              : '⚔️ Sem conexão — vale XP de tarefa comum até ligar a projeto, batalha, meta ou visão'),
                  ),
                  _Prop('Responsável', t.responsavel ?? '—'),
                  _Prop('XP tarefa vital', t.feita ? '+${t.xpGanho} XP ganhos' : '+${t.xpTarefa} XP ao concluir'),
                ],
              ),
              const SizedBox(height: 12),

              // ── Conexões ──
              _Card(
                titulo: 'CONEXÕES',
                cor: const Color(0xFFF472B6),
                children: [
                  _Prop(
                    'Projeto / Plano de ação',
                    t.projetoTitulo == null ? '—' : '${t.projetoIcone ?? '📁'} ${t.projetoTitulo}',
                    onTap: t.projectId == null ? null : () => context.push('/alinhamento/projetos/${t.projectId}'),
                  ),
                  _Prop('Tipo do projeto', tipoProjeto == null ? '—' : '${tipoProjeto.emoji} ${tipoProjeto.label}'),
                  _Prop(
                    'Hábito',
                    t.habitoTitulo == null ? '—' : '🔁 ${t.habitoTitulo}',
                    onTap: t.habitId == null ? null : () => context.push('/alinhamento/habitos/${t.habitId}'),
                  ),
                  _Prop(
                    'Avatar (ID Pessoal)',
                    t.identidadeTitulo == null ? '—' : '${t.identidadeIcone ?? '🧬'} ${t.identidadeTitulo}',
                    onTap: t.identityId == null ? null : () => context.push('/alinhamento/ids/${t.identityId}'),
                  ),
                  _Prop(
                    'Visão / Grande sonho',
                    t.visaoTitulo ?? '—',
                    onTap: t.visionId == null ? null : () => context.push('/alinhamento/visoes/${t.visionId}'),
                  ),
                  _Prop(
                    t.materialTipo == 'curso' ? 'Curso' : 'Livro / Curso',
                    t.materialTitulo == null ? '—' : '${t.materialTipo == 'curso' ? '🎓' : '📖'} ${t.materialTitulo}',
                  ),
                  _Prop(
                    'Batalha vital',
                    t.batalhaTitulo == null ? '—' : '⚔️ ${t.batalhaTitulo}',
                    onTap: t.projectId == null ? null : () => context.push('/alinhamento/projetos/${t.projectId}'),
                  ),
                  _Prop(
                    'Reuniões & Sprints',
                    t.reuniaoTitulo == null ? '—' : '${t.reuniaoTipo == 'sprint' ? '🏃' : '🗓️'} ${t.reuniaoTitulo}',
                  ),
                  _Prop('Cliente', t.clienteNome ?? '—'),
                  _Prop('Consultoria', t.consultoriaNome ?? '—'),
                ],
              ),

              // ── Conteúdo ──
              if (t.ehConteudo) ...[
                const SizedBox(height: 12),
                _Card(
                  titulo: 'CONTEÚDO',
                  cor: const Color(0xFFE05A9A),
                  destaque: t.performance == null
                      ? null
                      : 'Performance: ${t.performance!.nivel} · ${fmtKpi(t.performance!.engajamento, pct: true)} de engajamento',
                  children: [
                    _Prop(
                      'Tipo de conteúdo',
                      t.tipoConteudo == null ? '—' : '${t.tipoConteudo!.emoji} ${t.tipoConteudo!.label}',
                    ),
                    _Prop(
                      'Status do conteúdo',
                      t.statusConteudo == null ? '—' : '${t.statusConteudo!.emoji} ${t.statusConteudo!.label}',
                      onTap: () async {
                        final s = await _escolher(
                          context,
                          StatusConteudo.values,
                          (s) => '${s.emoji} ${s.label}',
                          t.statusConteudo,
                        );
                        if (s != null && context.mounted) await _atualizar(context, ref, {'statusConteudo': s.api});
                      },
                    ),
                    _Prop('Tema do conteúdo', t.temaNome ?? '—'),
                    _Prop('Canal', t.canalNome == null ? '—' : '${t.canalPlataforma?.emoji ?? '📺'} ${t.canalNome}'),
                    _Prop(
                      'Link do conteúdo',
                      t.linkConteudo ?? '—',
                      onTap: t.linkConteudo == null
                          ? null
                          : () => launchUrl(Uri.parse(t.linkConteudo!), mode: LaunchMode.externalApplication),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'MÉTRICAS & KPIs · ${plataforma.toUpperCase()}',
                            style: alnText(10.5, weight: FontWeight.w900, color: kAlnTextSec, spacing: 1.1),
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () => _editarKpis(context, ref, defs, plataforma),
                          icon: const Icon(Icons.edit_rounded, size: 14),
                          label: const Text('Atualizar'),
                        ),
                      ],
                    ),
                    Wrap(
                      spacing: 16,
                      runSpacing: 10,
                      children: [
                        for (final k in defs)
                          if (t.kpis[k.chave] != null)
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  fmtKpi(t.kpis[k.chave]!, pct: k.pct),
                                  style: alnText(15, weight: FontWeight.w800),
                                ),
                                Text(k.label, style: alnText(11, color: kAlnTextSec)),
                              ],
                            ),
                        if (!defs.any((k) => t.kpis[k.chave] != null))
                          Text('Sem métricas registradas ainda.', style: alnText(12.5, color: kAlnTextSec)),
                      ],
                    ),
                  ],
                ),
              ],

              // ── Imagens ──
              const SizedBox(height: 12),
              _ImagensTarefa(t: t, onSalvar: (ids) => _atualizar(context, ref, {'imagens': ids})),

              // ── Nota rápida ──
              const SizedBox(height: 12),
              Material(
                color: kAlnSurface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: const BorderSide(color: kAlnBorder),
                ),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () async {
                    final txt = await alnEditarTexto(context, titulo: 'Nota rápida', texto: t.notaRapida ?? '');
                    if (txt != null && context.mounted) await _atualizar(context, ref, {'notaRapida': txt});
                  },
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '📝 NOTA RÁPIDA',
                          style: alnText(11, weight: FontWeight.w900, color: kAlnTextSec, spacing: 1.1),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          (t.notaRapida ?? '').isEmpty
                              ? 'Toque para anotar ideias, roteiro ou contexto.'
                              : t.notaRapida!,
                          style: alnText(
                            14,
                            color: (t.notaRapida ?? '').isEmpty ? kAlnTextSec : Colors.white,
                          ).copyWith(height: 1.5),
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
    );
  }
}

String _d(DateTime? d) => d == null ? '—' : dataLonga(d);

String fmtNum(num v) => v % 1 == 0 ? v.toInt().toString() : v.toString();

class _Card extends StatelessWidget {
  final String titulo;
  final Color cor;
  final String? destaque;
  final Widget? acao;
  final List<Widget> children;
  const _Card({required this.titulo, required this.cor, required this.children, this.destaque, this.acao});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: kAlnBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  titulo,
                  style: alnText(11, weight: FontWeight.w900, color: cor, spacing: 1.2),
                ),
              ),
              ?acao,
            ],
          ),
          if (destaque != null && destaque!.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              destaque!,
              style: alnText(15, weight: FontWeight.w800, color: cor),
            ),
          ],
          const SizedBox(height: 8),
          ...children,
        ],
      ),
    );
  }
}

/// Linha de propriedade (rótulo à esquerda, valor à direita), estilo Notion.
class _Prop extends StatelessWidget {
  final String label;
  final String valor;
  final VoidCallback? onTap;
  const _Prop(this.label, this.valor, {this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 170,
              child: Text(label, style: alnText(13, color: kAlnTextSec)),
            ),
            Expanded(
              child: Text(
                valor,
                style: alnText(
                  13.5,
                  weight: FontWeight.w600,
                  color: onTap != null ? const Color(0xFF93C5FD) : Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Primeiro passo de 5 min, adiamentos, "o que está travando?" e energia que a tarefa exige.
class _AntiProcrastinacao extends StatelessWidget {
  final TarefaVital t;
  final Future<void> Function(Map<String, dynamic>) atualizar;
  const _AntiProcrastinacao({required this.t, required this.atualizar});

  @override
  Widget build(BuildContext context) {
    final trava = TravaTarefa.fromApi(t.trava);
    final energia = EnergiaTarefa.fromApi(t.energia);
    final travada = t.adiamentos >= 2;
    const laranja = Color(0xFFE8913A);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      decoration: BoxDecoration(
        color: travada ? laranja.withValues(alpha: 0.07) : kAlnSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: travada ? laranja.withValues(alpha: 0.5) : kAlnBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  travada ? '🧱 TRAVADA · ADIADA ${t.adiamentos}×' : '🚀 COMEÇAR',
                  style: alnText(11, weight: FontWeight.w900, color: travada ? laranja : kAlnPrimary, spacing: 1.2),
                ),
              ),
              if (!travada && t.adiamentos > 0)
                Text('adiada ${t.adiamentos}×', style: alnText(11.5, color: kAlnTextSec)),
            ],
          ),
          const SizedBox(height: 8),
          InkWell(
            onTap: () async {
              final txt = await alnEditarTexto(context, titulo: 'Primeiro passo (5 min)', texto: t.primeiroPasso ?? '');
              if (txt != null) await atualizar({'primeiroPasso': txt});
            },
            child: Row(
              children: [
                const Text('👣 ', style: TextStyle(fontSize: 15)),
                Expanded(
                  child: Text(
                    (t.primeiroPasso ?? '').isEmpty
                        ? 'Qual o primeiro passo de 5 minutos? (toque para definir)'
                        : 'Primeiro passo: ${t.primeiroPasso}',
                    style: alnText(
                      13.5,
                      weight: FontWeight.w600,
                      color: (t.primeiroPasso ?? '').isEmpty ? kAlnTextSec : Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (travada || trava != null) ...[
            const SizedBox(height: 12),
            Text('O que está travando?', style: alnText(13, weight: FontWeight.w700)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final x in TravaTarefa.values)
                  ChoiceChip(
                    selected: trava == x,
                    onSelected: (sel) => atualizar({'trava': sel ? x.api : null}),
                    label: Text('${x.emoji} ${x.label}'),
                    labelStyle: alnText(12, weight: FontWeight.w600, color: trava == x ? Colors.white : kAlnTextSec),
                    selectedColor: laranja.withValues(alpha: 0.35),
                    backgroundColor: kAlnSurfaceAlt,
                    showCheckmark: false,
                  ),
              ],
            ),
            if (trava != null) ...[
              const SizedBox(height: 8),
              Text('💡 ${kSugestaoTrava[trava]}', style: alnText(13, weight: FontWeight.w600)),
            ],
            if (trava == TravaTarefa.capacidade) _HabilidadeDestrava(t: t, atualizar: atualizar),
          ],
          const SizedBox(height: 12),
          Text('Energia que exige', style: alnText(12, color: kAlnTextSec)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            children: [
              for (final e in EnergiaTarefa.values)
                ChoiceChip(
                  selected: energia == e,
                  onSelected: (sel) => atualizar({'energia': sel ? e.api : null}),
                  label: Text('${e.emoji} ${e.label}'),
                  labelStyle: alnText(12, weight: FontWeight.w600, color: energia == e ? Colors.white : kAlnTextSec),
                  selectedColor: kAlnPrimary.withValues(alpha: 0.35),
                  backgroundColor: kAlnSurfaceAlt,
                  showCheckmark: false,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// "Não me sinto capaz": a tarefa ganha uma habilidade para desenvolver (Desenvolvimento Pessoal → Competência).
class _HabilidadeDestrava extends ConsumerWidget {
  final TarefaVital t;
  final Future<void> Function(Map<String, dynamic>) atualizar;
  const _HabilidadeDestrava({required this.t, required this.atualizar});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final habs = ref.watch(habilidadesProvider).value?.habilidades ?? const [];
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('🧠 Qual habilidade te deixa capaz desta tarefa?', style: alnText(12.5, weight: FontWeight.w700)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final h in habs.where((h) => h.status != StatusHabilidade.pausada).take(12))
                ChoiceChip(
                  selected: t.skillId == h.id,
                  onSelected: (s) => atualizar({'skillId': s ? h.id : null}),
                  label: Text(h.nome),
                  showCheckmark: false,
                ),
            ],
          ),
          if (t.skillId != null)
            TextButton(
              onPressed: () => context.push('/alinhamento/habilidades/${t.skillId}'),
              child: const Text('Abrir habilidade e estudar 25 min'),
            ),
        ],
      ),
    );
  }
}

/// Imagens anexadas à tarefa (prints, referências, mockups). Cada imagem é enviada
/// ao servidor e a lista de storageIds é gravada na tarefa.
class _ImagensTarefa extends ConsumerStatefulWidget {
  final TarefaVital t;
  final Future<void> Function(List<String> ids) onSalvar;
  const _ImagensTarefa({required this.t, required this.onSalvar});

  @override
  ConsumerState<_ImagensTarefa> createState() => _ImagensTarefaState();
}

class _ImagensTarefaState extends ConsumerState<_ImagensTarefa> {
  bool _ocupado = false;

  Future<void> _run(Future<void> Function() fn) async {
    setState(() => _ocupado = true);
    try {
      await fn();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  Future<void> _adicionar() async {
    final picked = await FilePicker.pickFile(type: FileType.image);
    if (picked == null || !mounted) return;
    if (widget.t.imagens.length >= 20) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Máximo de 20 imagens por tarefa.')));
      return;
    }
    await _run(() async {
      final bytes = await picked.readAsBytes();
      final id = await ref.read(alinhamentoRepositoryProvider).uploadImagem(bytes, picked.name);
      await widget.onSalvar([...widget.t.imagens, id]);
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.t;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '🖼️ IMAGENS${t.imagens.isEmpty ? '' : ' (${t.imagens.length})'}',
          style: alnText(11, weight: FontWeight.w900, color: kAlnTextSec, spacing: 1.1),
        ),
        const SizedBox(height: 8),
        AlnGaleria(
          imagens: [
            for (var i = 0; i < t.imagens.length; i++)
              (id: t.imagens[i], url: i < t.imagensUrls.length ? t.imagensUrls[i] : null),
          ],
          ocupado: _ocupado,
          addLabel: 'Adicionar imagem à tarefa',
          onAdd: _adicionar,
          onRemove: (id) => _run(() => widget.onSalvar([...t.imagens.where((x) => x != id)])),
        ),
      ],
    );
  }
}
