import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/alinhamento_repository.dart';
import '../data/tarefa_vital.dart';
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'assistente_bot.dart' show abrirAssistente;
import 'execucao_widgets.dart';

const kCorVital3 = Color(0xFFF5B942);
const _vermelho = Color(0xFFF87171);
const _verde = Color(0xFF10B981);

/// Alterna entre Hábitos (rotina) e Tarefas Vitais (execução única) na mesma aba.
class HabitosTarefasSwitch extends StatelessWidget {
  final bool tarefas;
  const HabitosTarefasSwitch({super.key, required this.tarefas});

  @override
  Widget build(BuildContext context) => SegmentedButton<bool>(
    segments: const [
      ButtonSegment(value: false, label: Text('🔁 Hábitos')),
      ButtonSegment(value: true, label: Text('⚔️ Tarefas')),
    ],
    selected: {tarefas},
    showSelectedIcon: false,
    onSelectionChanged: (s) {
      if (s.first != tarefas) context.go(s.first ? '/alinhamento/tarefas' : '/alinhamento/habitos');
    },
  );
}

enum _Visao {
  hoje('Hoje'),
  atrasadas('Atrasadas'),
  proximas('Próximas'),
  abertas('Abertas'),
  conteudo('Conteúdo'),
  feitas('Feitas'),
  todas('Todas');

  final String label;
  const _Visao(this.label);
}

/// Tarefas Vitais: Vital 3, prazos, tempo gasto, recorrência e conteúdo.
class TarefasScreen extends ConsumerStatefulWidget {
  /// Filtra por projeto (ex.: quadro do projeto).
  final String? projetoId;

  /// lista | kanban | matriz
  final String? visaoInicial;
  const TarefasScreen({super.key, this.projetoId, this.visaoInicial});

  @override
  ConsumerState<TarefasScreen> createState() => _TarefasScreenState();
}

class _TarefasScreenState extends ConsumerState<TarefasScreen> {
  _Visao _visao = _Visao.abertas;
  TipoTarefa? _tipo;
  late String _modo = widget.visaoInicial ?? 'lista';
  late String? _projeto = widget.projetoId;

  bool _filtra(TarefaVital t, DateTime hoje) {
    if (_tipo != null && t.tipo != _tipo) return false;
    if (_projeto != null && t.projectId != _projeto) return false;
    final prazo = t.prazo ?? t.dataInicio;
    switch (_visao) {
      case _Visao.hoje:
        return t.aberta && (t.top3 || (prazo != null && !prazo.isAfter(hoje)));
      case _Visao.atrasadas:
        return t.atrasada;
      case _Visao.proximas:
        return t.aberta && prazo != null && prazo.isAfter(hoje);
      case _Visao.abertas:
        return t.aberta;
      case _Visao.conteudo:
        return t.ehConteudo;
      case _Visao.feitas:
        return t.feita;
      case _Visao.todas:
        return true;
    }
  }

  @override
  Widget build(BuildContext context) {
    final dados = ref.watch(tarefasVitaisProvider);
    final agora = DateTime.now();
    final hoje = DateTime(agora.year, agora.month, agora.day);
    return AlnScaffold(
      backgroundColor: kAlnBackground,
      bottomNavigationBar: const AlnBottomNav(index: AlnBottomNav.acao),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text('Tarefas Vitais', style: alnText(20, weight: FontWeight.w800, spacing: -0.4)),
        actions: [
          IconButton(
            tooltip: 'Canais, clientes, temas e consultorias',
            icon: const Icon(Icons.hub_outlined, color: kAlnTextSec),
            onPressed: () async {
              await context.push('/alinhamento/tarefas/cadastros');
              ref.invalidate(tarefasVitaisProvider);
            },
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: kAlnPrimary,
        foregroundColor: Colors.white,
        onPressed: () => abrirAssistente(context, fluxo: 'tarefa'),
        icon: const Icon(Icons.add_task_rounded),
        label: Text('Nova tarefa vital', style: alnText(14, weight: FontWeight.w700)),
      ),
      body: dados.when(
        loading: () => const Center(child: CircularProgressIndicator(color: kAlnPrimary)),
        error: (e, _) => Center(
          child: Text(e.toString(), style: alnText(13, color: kAlnTextSec)),
        ),
        data: (d) {
          final r = d.resumo;
          final vital3 = d.tarefas.where((t) => t.top3 && t.aberta).toList();
          final lista = d.tarefas.where((t) => _filtra(t, hoje)).toList()
            ..sort((a, b) {
              if (_visao == _Visao.feitas) return b.feitaEm!.compareTo(a.feitaEm!);
              final pa = a.prazo ?? a.dataInicio;
              final pb = b.prazo ?? b.dataInicio;
              if (pa == null && pb != null) return 1;
              if (pb == null && pa != null) return -1;
              final c = pa == null ? 0 : pa.compareTo(pb!);
              if (c != 0) return c;
              int peso(TarefaVital t) => t.prioridade?.index ?? 3;
              return peso(a).compareTo(peso(b));
            });
          // Agrupa por status (exceto nas feitas).
          final grupos = <StatusTarefa, List<TarefaVital>>{};
          for (final t in lista) {
            grupos.putIfAbsent(_visao == _Visao.feitas ? StatusTarefa.feito : t.status, () => []).add(t);
          }

          return RefreshIndicator(
            color: kAlnPrimary,
            onRefresh: () async {
              ref.invalidate(tarefasVitaisProvider);
              ref.invalidate(painelExecucaoProvider);
            },
            child: ListView(
              padding: const EdgeInsets.only(bottom: 96),
              children: [
                AlnCentro(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          _kpi('Abertas', '${r.abertas}', kAlnPrimary),
                          _kpi('Atrasadas', '${r.atrasadas}', r.atrasadas > 0 ? _vermelho : kAlnTextSec),
                          _kpi('Para hoje', '${r.paraHoje}', kCorVital3),
                          _kpi('Feitas (7 dias)', '${r.feitasSemana}', _verde),
                          _kpi('Tempo (7 dias)', fmtHoraMin(r.minutosSemana), kAlnTextSec),
                          _kpi('XP tarefas vitais', '${r.xpTarefasVitais}', kAlnGold),
                        ],
                      ),
                      const SizedBox(height: 20),
                      _Vital3(tarefas: vital3),
                      if (ref.watch(painelExecucaoProvider).value case final painel?) ...[
                        const SizedBox(height: 12),
                        CargaDiaCard(carga: painel.carga),
                      ],
                      const SizedBox(height: 20),
                      Row(
                        children: [
                          SegmentedButton<String>(
                            segments: const [
                              ButtonSegment(
                                value: 'lista',
                                label: Text('Lista'),
                                icon: Icon(Icons.view_list_rounded, size: 16),
                              ),
                              ButtonSegment(
                                value: 'kanban',
                                label: Text('Quadro'),
                                icon: Icon(Icons.view_kanban_rounded, size: 16),
                              ),
                              ButtonSegment(
                                value: 'matriz',
                                label: Text('Matriz'),
                                icon: Icon(Icons.grid_view_rounded, size: 16),
                              ),
                            ],
                            selected: {_modo},
                            showSelectedIcon: false,
                            onSelectionChanged: (v) => setState(() => _modo = v.first),
                          ),
                          const SizedBox(width: 8),
                          if (_projeto != null)
                            Flexible(
                              child: InputChip(
                                label: Text(
                                  d.tarefas.where((t) => t.projectId == _projeto).firstOrNull?.projetoTitulo ??
                                      'Projeto',
                                  overflow: TextOverflow.ellipsis,
                                ),
                                avatar: const Text('📁'),
                                onDeleted: () => setState(() => _projeto = null),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      if (_modo == 'lista')
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              for (final v in _Visao.values)
                                Padding(
                                  padding: const EdgeInsets.only(right: 6),
                                  child: _chip(v.label, _visao == v, () => setState(() => _visao = v)),
                                ),
                            ],
                          ),
                        ),
                      const SizedBox(height: 8),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            for (final t in TipoTarefa.values)
                              Padding(
                                padding: const EdgeInsets.only(right: 6),
                                child: _chip(
                                  '${t.emoji} ${t.label}',
                                  _tipo == t,
                                  () => setState(() => _tipo = _tipo == t ? null : t),
                                  pequeno: true,
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      AlnAddField(
                        hint: 'Nova tarefa vital (rápida)',
                        onAdd: (txt) async {
                          try {
                            await ref.read(alinhamentoRepositoryProvider).criarTarefa({
                              'titulo': txt,
                              'vital': true,
                              if (_tipo != null) 'tipoTarefa': _tipo!.api,
                              'projectId': ?_projeto,
                            });
                          } catch (e) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
                            }
                          }
                          ref.invalidate(tarefasVitaisProvider);
                        },
                      ),
                      const SizedBox(height: 8),
                      if (_modo == 'kanban')
                        KanbanTarefas(
                          tarefas: d.tarefas
                              .where(
                                (t) =>
                                    (_tipo == null || t.tipo == _tipo) && (_projeto == null || t.projectId == _projeto),
                              )
                              .toList(),
                        )
                      else if (_modo == 'matriz')
                        MatrizVital(
                          tarefas: d.tarefas
                              .where(
                                (t) =>
                                    t.aberta &&
                                    (_tipo == null || t.tipo == _tipo) &&
                                    (_projeto == null || t.projectId == _projeto),
                              )
                              .toList(),
                        )
                      else ...[
                        if (lista.isEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 32),
                            child: Center(
                              child: Text(
                                d.tarefas.isEmpty
                                    ? 'Tarefas vitais são as batalhas que movem seus projetos, metas e sonhos.'
                                    : 'Nada por aqui com esse filtro.',
                                textAlign: TextAlign.center,
                                style: alnText(14, color: kAlnTextSec),
                              ),
                            ),
                          ),
                        for (final s in StatusTarefa.values)
                          if (grupos[s] != null) ...[
                            Padding(
                              padding: const EdgeInsets.only(top: 14, bottom: 8),
                              child: Text(
                                '${s.emoji} ${s.label.toUpperCase()} · ${grupos[s]!.length}',
                                style: alnText(11, weight: FontWeight.w800, color: kAlnTextSec, spacing: 1.1),
                              ),
                            ),
                            for (final t in grupos[s]!)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: TarefaVitalCard(t: t),
                              ),
                          ],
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

  Widget _chip(String label, bool sel, VoidCallback onTap, {bool pequeno = false}) => ChoiceChip(
    selected: sel,
    onSelected: (_) => onTap(),
    label: Text(label),
    visualDensity: pequeno ? VisualDensity.compact : null,
    labelStyle: alnText(pequeno ? 11.5 : 12.5, weight: FontWeight.w600, color: sel ? Colors.white : kAlnTextSec),
    selectedColor: kAlnPrimary.withValues(alpha: 0.35),
    backgroundColor: kAlnSurface,
    side: BorderSide(color: sel ? kAlnPrimary : kAlnBorder),
    showCheckmark: false,
  );

  Widget _kpi(String label, String valor, Color cor) => Container(
    width: 132,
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

/// As 3 tarefas que decidem o momento.
class _Vital3 extends StatelessWidget {
  final List<TarefaVital> tarefas;
  const _Vital3({required this.tarefas});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: kCorVital3.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: kCorVital3.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '⭐ VITAL 3',
                  style: alnText(12, weight: FontWeight.w900, color: kCorVital3, spacing: 1.2),
                ),
              ),
              Text(
                '${tarefas.length}/3',
                style: alnText(12, weight: FontWeight.w800, color: kCorVital3),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            tarefas.isEmpty
                ? 'Escolha até 3 tarefas que, se feitas, fazem o dia valer. Marque ⭐ na tarefa.'
                : 'Se só isso for feito, o dia já valeu.',
            style: alnText(12.5, color: kAlnTextSec),
          ),
          if (tarefas.isNotEmpty) const SizedBox(height: 10),
          for (final t in tarefas)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: TarefaVitalCard(t: t),
            ),
        ],
      ),
    );
  }
}

/// Cartão de uma tarefa vital (checkbox = Feito?).
class TarefaVitalCard extends ConsumerWidget {
  final TarefaVital t;
  const TarefaVitalCard({super.key, required this.t});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final corPrazo = t.atrasada
        ? _vermelho
        : (t.diasRestantes != null && t.diasRestantes! <= 1 && t.aberta ? kCorVital3 : kAlnTextSec);
    final detalhes = [
      if (t.evento) '📅 Evento',
      if (t.tipo != null) '${t.tipo!.emoji} ${t.tipo!.label}',
      if (t.projetoTitulo != null) '${t.projetoIcone ?? '📁'} ${t.projetoTitulo}',
      if (t.batalhaTitulo != null) '⚔️ ${t.batalhaTitulo}',
      if (t.canalNome != null) '📺 ${t.canalNome}',
      if (t.clienteNome != null) '👥 ${t.clienteNome}',
      if (t.statusConteudo != null) '${t.statusConteudo!.emoji} ${t.statusConteudo!.label}',
      if (t.minutos > 0 || (t.tempoEsperado ?? 0) > 0)
        '⏱️ ${fmtDuracao(t.minutos)}${(t.tempoEsperado ?? 0) > 0 ? ' / ${fmtDuracao(t.tempoEsperado!)}' : ''}',
      if (t.recorrencia != Recorrencia.nenhuma) '🔁 ${t.recorrencia.label}',
      if (t.responsavel != null) '👤 ${t.responsavel}',
    ].join(' · ');
    return Material(
      color: kAlnSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: t.atrasada ? const Color(0x66F87171) : kAlnBorder),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () async {
          await context.push('/alinhamento/tarefas/${t.id}');
          ref.invalidate(tarefasVitaisProvider);
        },
        child: Padding(
          padding: const EdgeInsets.fromLTRB(6, 8, 12, 10),
          child: Row(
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
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${t.top3 ? '⭐ ' : ''}${t.vital ? '⚔️ ' : ''}${t.titulo}',
                        style: alnText(
                          14.5,
                          weight: FontWeight.w700,
                          color: t.feita ? kAlnTextSec : Colors.white,
                        ).copyWith(decoration: t.feita ? TextDecoration.lineThrough : null),
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 8,
                        runSpacing: 2,
                        children: [
                          if (t.prioridade != null)
                            Text(
                              '${t.prioridade!.emoji} ${t.prioridade!.label}',
                              style: alnText(11.5, color: kAlnTextSec),
                            ),
                          Text(
                            t.statusDeadline,
                            style: alnText(11.5, weight: FontWeight.w700, color: corPrazo),
                          ),
                          if (t.prazo != null && t.aberta)
                            Text(dataLonga(t.prazo!), style: alnText(11.5, color: kAlnTextSec)),
                          if (t.xpTarefa > 0 && t.aberta)
                            Text('+${t.xpTarefa} XP', style: alnText(11.5, color: kAlnGold)),
                        ],
                      ),
                      if (detalhes.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(detalhes, style: alnText(11.5, color: kAlnTextSec)),
                      ],
                      if (!t.vitalValida && t.aberta) ...[
                        const SizedBox(height: 3),
                        Text(
                          '⚔️ Vital sem conexão: ligue a um projeto, batalha, meta ou visão (senão vale XP de tarefa comum).',
                          style: alnText(11.5, color: kCorVital3),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Quadro (kanban) por status: arraste o cartão para outra coluna para mudar o status.
class KanbanTarefas extends ConsumerWidget {
  final List<TarefaVital> tarefas;
  const KanbanTarefas({super.key, required this.tarefas});

  static const _colunas = [StatusTarefa.aFazer, StatusTarefa.emAndamento, StatusTarefa.aguardando, StatusTarefa.feito];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final limite = DateTime.now().subtract(const Duration(days: 7));
    Future<void> mover(TarefaVital t, StatusTarefa s) async {
      if (t.status == s) return;
      try {
        await ref.read(alinhamentoRepositoryProvider).updateRegistro('tarefa', t.id, {'status': s.api});
      } catch (e) {
        if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
      ref.invalidate(tarefasVitaisProvider);
      ref.invalidate(painelExecucaoProvider);
    }

    return SizedBox(
      height: 560,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          for (final s in _colunas)
            DragTarget<TarefaVital>(
              onWillAcceptWithDetails: (d) => d.data.status != s,
              onAcceptWithDetails: (d) => mover(d.data, s),
              builder: (context, candidatos, _) {
                final itens = tarefas.where((t) {
                  if (t.status != s) return false;
                  // Feitas: só as da última semana, para o quadro não crescer sem fim.
                  return s != StatusTarefa.feito || (t.feitaEm != null && t.feitaEm!.isAfter(limite));
                }).toList();
                return Container(
                  width: 270,
                  margin: const EdgeInsets.only(right: 10),
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: candidatos.isNotEmpty
                        ? kAlnPrimary.withValues(alpha: 0.12)
                        : kAlnSurface.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: candidatos.isNotEmpty ? kAlnPrimary : kAlnBorder),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(4, 2, 4, 8),
                        child: Text(
                          '${s.emoji} ${s.label} · ${itens.length}',
                          style: alnText(12.5, weight: FontWeight.w800),
                        ),
                      ),
                      Expanded(
                        child: ListView(
                          children: [
                            for (final t in itens)
                              LongPressDraggable<TarefaVital>(
                                data: t,
                                feedback: Material(
                                  color: Colors.transparent,
                                  child: SizedBox(
                                    width: 250,
                                    child: Opacity(opacity: 0.9, child: _CartaoKanban(t: t)),
                                  ),
                                ),
                                childWhenDragging: Opacity(opacity: 0.3, child: _CartaoKanban(t: t)),
                                child: _CartaoKanban(t: t),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}

class _CartaoKanban extends ConsumerWidget {
  final TarefaVital t;
  const _CartaoKanban({required this.t});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: kAlnSurfaceAlt,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () async {
            await context.push('/alinhamento/tarefas/${t.id}');
            ref.invalidate(tarefasVitaisProvider);
          },
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${t.top3 ? '⭐ ' : ''}${t.vital ? '⚔️ ' : ''}${t.titulo}',
                  style: alnText(13, weight: FontWeight.w700),
                ),
                const SizedBox(height: 3),
                Text(
                  [
                    t.statusDeadline,
                    if (t.projetoTitulo != null) '📁 ${t.projetoTitulo}',
                    if (t.prioridade != null) t.prioridade!.emoji,
                  ].join(' · '),
                  style: alnText(11, color: t.atrasada ? _vermelho : kAlnTextSec),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Diagrama de Tarefas Vitais: vital (com conexão) × urgente (prazo em até 2 dias ou atrasada).
class MatrizVital extends StatelessWidget {
  final List<TarefaVital> tarefas;
  const MatrizVital({super.key, required this.tarefas});

  static bool urgente(TarefaVital t) => t.atrasada || (t.diasRestantes != null && t.diasRestantes! <= 2) || t.top3;
  static bool vital(TarefaVital t) => t.vital && t.vitalValida;

  @override
  Widget build(BuildContext context) {
    final quadrantes = [
      (
        '🔥 Fazer agora',
        'Vital e urgente — proteja tempo hoje.',
        _vermelho,
        tarefas.where((t) => vital(t) && urgente(t)).toList(),
      ),
      (
        '🗓️ Agendar e proteger',
        'Vital, não urgente — onde mora o progresso real.',
        _verde,
        tarefas.where((t) => vital(t) && !urgente(t)).toList(),
      ),
      (
        '🤝 Delegar ou reduzir',
        'Urgente, não vital — faça a versão mínima.',
        kCorVital3,
        tarefas.where((t) => !vital(t) && urgente(t)).toList(),
      ),
      (
        '🚫 Eliminar',
        'Nem vital nem urgente — mande para a Lista do Não.',
        kAlnTextSec,
        tarefas.where((t) => !vital(t) && !urgente(t)).toList(),
      ),
    ];
    return LayoutBuilder(
      builder: (context, c) {
        final cols = c.maxWidth >= 640 ? 2 : 1;
        final w = (c.maxWidth - 10 * (cols - 1)) / cols;
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final (titulo, dica, cor, itens) in quadrantes)
              Container(
                width: w,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: cor.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: cor.withValues(alpha: 0.4)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$titulo · ${itens.length}',
                      style: alnText(14, weight: FontWeight.w800, color: cor),
                    ),
                    Text(dica, style: alnText(11.5, color: kAlnTextSec)),
                    const SizedBox(height: 8),
                    if (itens.isEmpty) Text('—', style: alnText(12, color: kAlnTextSec)),
                    for (final t in itens.take(8)) _CartaoKanban(t: t),
                    if (itens.length > 8) Text('+${itens.length - 8}', style: alnText(12, color: kAlnTextSec)),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}
