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

  bool _filtra(TarefaVital t, DateTime hoje, [_Visao? visao]) {
    if (_tipo != null && t.tipo != _tipo) return false;
    if (_projeto != null && t.projectId != _projeto) return false;
    final prazo = t.prazo ?? t.dataInicio;
    switch (visao ?? _visao) {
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
      floatingActionButton: MediaQuery.sizeOf(context).width >= 720
          ? FloatingActionButton.extended(
              backgroundColor: kAlnPrimary,
              foregroundColor: Colors.white,
              onPressed: () => abrirAssistente(context, fluxo: 'tarefa'),
              icon: const Icon(Icons.add_task_rounded),
              label: Text('Nova tarefa vital', style: alnText(14, weight: FontWeight.w700)),
            )
          : FloatingActionButton(
              backgroundColor: kAlnPrimary,
              foregroundColor: Colors.white,
              tooltip: 'Nova tarefa vital',
              onPressed: () => abrirAssistente(context, fluxo: 'tarefa'),
              child: const Icon(Icons.add_task_rounded),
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
                      _BarraResumo(
                        itens: [
                          ('Abertas','${r.abertas}', kAlnPrimary),
                          ('Atrasadas', '${r.atrasadas}', r.atrasadas > 0 ? _vermelho : kAlnTextSec),
                          ('Para hoje', '${r.paraHoje}', kCorVital3),
                          ('Feitas · 7d', '${r.feitasSemana}', kAlnTextSec),
                          ('Tempo · 7d', fmtHoraMin(r.minutosSemana), kAlnTextSec),
                          ('XP vitais', '${r.xpTarefasVitais}', kAlnGold),
                        ],
                      ),
                      const SizedBox(height: 16),
                      LayoutBuilder(
                        builder: (context, c) {
                          final carga = ref.watch(painelExecucaoProvider).value;
                          final vital = _Vital3(tarefas: vital3);
                          if (carga == null) return vital;
                          final cargaW = CargaDiaCard(carga: carga.carga);
                          if (c.maxWidth < 720) {
                            return Column(children: [vital, const SizedBox(height: 12), cargaW]);
                          }
                          return IntrinsicHeight(
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Expanded(child: vital),
                                const SizedBox(width: 12),
                                Expanded(child: cargaW),
                              ],
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 20),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(3),
                            decoration: BoxDecoration(
                              color: kAlnSurface,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: kAlnBorder),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _modoBtn('lista', 'Lista', Icons.view_list_rounded),
                                _modoBtn('kanban', 'Quadro', Icons.view_kanban_rounded),
                                _modoBtn('matriz', 'Matriz', Icons.grid_view_rounded),
                              ],
                            ),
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
                                  child: _pill(
                                    v.label,
                                    _visao == v,
                                    () => setState(() => _visao = v),
                                    contagem: v == _Visao.todas ? null : d.tarefas.where((t) => _filtra(t, hoje, v)).length,
                                    alerta: v == _Visao.atrasadas,
                                  ),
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
                            padding: const EdgeInsets.symmetric(vertical: 40),
                            child: Center(
                              child: Column(
                                children: [
                                  Text(d.tarefas.isEmpty ? '⚔️' : '🔎', style: const TextStyle(fontSize: 40)),
                                  const SizedBox(height: 10),
                                  Text(
                                    d.tarefas.isEmpty
                                        ? 'Tarefas vitais são as batalhas que movem seus projetos, metas e sonhos.'
                                        : 'Nada por aqui com esse filtro.',
                                    textAlign: TextAlign.center,
                                    style: alnText(14, color: kAlnTextSec),
                                  ),
                                  if (d.tarefas.isEmpty) ...[
                                    const SizedBox(height: 14),
                                    FilledButton.icon(
                                      style: FilledButton.styleFrom(backgroundColor: kAlnPrimary),
                                      onPressed: () => abrirAssistente(context, fluxo: 'tarefa'),
                                      icon: const Icon(Icons.add_task_rounded, size: 18),
                                      label: const Text('Criar primeira tarefa'),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        for (final s in StatusTarefa.values)
                          if (grupos[s] != null) ...[
                            Padding(
                              padding: const EdgeInsets.only(top: 18, bottom: 10),
                              child: Row(
                                children: [
                                  Container(
                                    width: 8,
                                    height: 8,
                                    decoration: BoxDecoration(color: _corStatus(s), shape: BoxShape.circle),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    s.label.toUpperCase(),
                                    style: alnText(11, weight: FontWeight.w800, color: kAlnTextSec, spacing: 1.1),
                                  ),
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                                    decoration: BoxDecoration(
                                      color: kAlnSurfaceAlt,
                                      borderRadius: BorderRadius.circular(99),
                                    ),
                                    child: Text(
                                      '${grupos[s]!.length}',
                                      style: alnText(11, weight: FontWeight.w700, color: kAlnTextSec),
                                    ),
                                  ),
                                ],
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

  Widget _modoBtn(String valor, String label, IconData icone) {
    final sel = _modo == valor;
    return InkWell(
      borderRadius: BorderRadius.circular(9),
      onTap: () => setState(() => _modo = valor),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: sel ? kAlnPrimary : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icone, size: 15, color: sel ? Colors.white : kAlnTextSec),
            const SizedBox(width: 6),
            Text(label, style: alnText(12.5, weight: FontWeight.w700, color: sel ? Colors.white : kAlnTextSec)),
          ],
        ),
      ),
    );
  }

  Widget _pill(String label, bool sel, VoidCallback onTap, {int? contagem, bool alerta = false}) {
    final cor = sel ? Colors.white : kAlnTextSec;
    return InkWell(
      borderRadius: BorderRadius.circular(99),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: sel ? kAlnPrimary.withValues(alpha: 0.22) : Colors.transparent,
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: sel ? kAlnPrimary : Colors.transparent),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(label, style: alnText(12.5, weight: FontWeight.w700, color: cor)),
            if (contagem != null && contagem > 0) ...[
              const SizedBox(width: 6),
              Text(
                '$contagem',
                style: alnText(
                  11.5,
                  weight: FontWeight.w800,
                  color: alerta && !sel ? _vermelho : (sel ? kAlnPrimary : kAlnTextSec.withValues(alpha: 0.7)),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

Color _corStatus(StatusTarefa s) => switch (s) {
  StatusTarefa.aFazer => kAlnTextSec,
  StatusTarefa.emAndamento => const Color(0xFF60A5FA),
  StatusTarefa.aguardando => kCorVital3,
  StatusTarefa.feito => _verde,
  StatusTarefa.cancelado => _vermelho,
};

/// Faixa única de indicadores (substitui os 6 cartões).
class _BarraResumo extends StatelessWidget {
  final List<(String, String, Color)> itens;
  const _BarraResumo({required this.itens});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: kAlnBorder),
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceEvenly,
        runSpacing: 12,
        children: [
          for (final (label, valor, cor) in itens)
            SizedBox(
              width: 112,
              child: Column(
                children: [
                  Text(valor, style: alnText(22, weight: FontWeight.w900, color: cor, spacing: -0.5)),
                  const SizedBox(height: 2),
                  Text(label, style: alnText(11, color: kAlnTextSec)),
                ],
              ),
            ),
        ],
      ),
    );
  }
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
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [kCorVital3.withValues(alpha: 0.12), kCorVital3.withValues(alpha: 0.03)],
        ),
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
                  'VITAL 3',
                  style: alnText(12, weight: FontWeight.w900, color: kCorVital3, spacing: 1.2),
                ),
              ),
              for (var i = 0; i < 3; i++)
                Padding(
                  padding: const EdgeInsets.only(left: 3),
                  child: Icon(
                    i < tarefas.length ? Icons.star_rounded : Icons.star_outline_rounded,
                    size: 20,
                    color: i < tarefas.length ? kCorVital3 : kCorVital3.withValues(alpha: 0.4),
                  ),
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
    final venceHoje = t.diasRestantes != null && t.diasRestantes! <= 1 && t.aberta;
    final corPrazo = t.atrasada ? _vermelho : (venceHoje ? kCorVital3 : kAlnTextSec);
    final corBarra = t.feita ? _verde : (t.atrasada ? _vermelho : (venceHoje ? kCorVital3 : kAlnPrimary));
    final temTempo = t.minutos > 0 || (t.tempoEsperado ?? 0) > 0;
    final chips = <Widget>[
      _MiniChip(t.statusDeadline, cor: corPrazo, forte: t.atrasada || venceHoje),
      if (t.prazo != null && t.aberta) _MiniChip(dataLonga(t.prazo!)),
      if (t.prioridade != null) _MiniChip('${t.prioridade!.emoji} ${t.prioridade!.label}'),
      if (t.xpTarefa > 0 && t.aberta) _MiniChip('+${t.xpTarefa} XP', cor: kAlnGold),
      if (temTempo)
        _MiniChip(
          '⏱️ ${fmtDuracao(t.minutos)}${(t.tempoEsperado ?? 0) > 0 ? ' / ${fmtDuracao(t.tempoEsperado!)}' : ''}',
        ),
      if (t.evento) const _MiniChip('📅 Evento'),
      if (t.tipo != null) _MiniChip('${t.tipo!.emoji} ${t.tipo!.label}'),
      if (t.projetoTitulo != null) _MiniChip('${t.projetoIcone ?? '📁'} ${t.projetoTitulo}'),
      if (t.batalhaTitulo != null) _MiniChip('⚔️ ${t.batalhaTitulo}'),
      if (t.canalNome != null) _MiniChip('📺 ${t.canalNome}'),
      if (t.clienteNome != null) _MiniChip('👥 ${t.clienteNome}'),
      if (t.statusConteudo != null) _MiniChip('${t.statusConteudo!.emoji} ${t.statusConteudo!.label}'),
      if (t.recorrencia != Recorrencia.nenhuma) _MiniChip('🔁 ${t.recorrencia.label}'),
      if (t.responsavel != null) _MiniChip('👤 ${t.responsavel}'),
    ];
    return Material(
      color: kAlnSurface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: kAlnBorder),
      ),
      child: InkWell(
        hoverColor: kAlnSurfaceAlt,
        onTap: () async {
          await context.push('/alinhamento/tarefas/${t.id}');
          ref.invalidate(tarefasVitaisProvider);
        },
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(width: 3, color: corBarra),
              Padding(
                padding: const EdgeInsets.fromLTRB(6, 6, 0, 0),
                child: Align(
                  alignment: Alignment.topCenter,
                  child: Checkbox(
                    value: t.feita,
                    activeColor: _verde,
                    side: const BorderSide(color: kAlnTextSec, width: 1.5),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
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
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(2, 12, 14, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${t.top3 ? '⭐ ' : ''}${t.titulo}',
                        style: alnText(
                          15,
                          weight: FontWeight.w700,
                          color: t.feita ? kAlnTextSec : Colors.white,
                        ).copyWith(decoration: t.feita ? TextDecoration.lineThrough : null),
                      ),
                      const SizedBox(height: 8),
                      Wrap(spacing: 6, runSpacing: 6, children: chips),
                      if (!t.vitalValida && t.aberta) ...[
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: kCorVital3.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.link_off_rounded, size: 14, color: kCorVital3),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  'Sem conexão: ligue a um projeto, batalha, meta ou visão para valer XP de vital.',
                                  style: alnText(11.5, color: kCorVital3),
                                ),
                              ),
                            ],
                          ),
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

class _MiniChip extends StatelessWidget {
  final String texto;
  final Color? cor;
  final bool forte;
  const _MiniChip(this.texto, {this.cor, this.forte = false});

  @override
  Widget build(BuildContext context) {
    final c = cor ?? kAlnTextSec;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: forte ? c.withValues(alpha: 0.15) : kAlnSurfaceAlt,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(texto, style: alnText(11.5, weight: forte ? FontWeight.w700 : FontWeight.w500, color: c)),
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
                          '${s.label.toUpperCase()} · ${itens.length}',
                          style: alnText(11.5, weight: FontWeight.w800, color: _corStatus(s), spacing: 1.0),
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
          child: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border(
                left: BorderSide(
                  width: 3,
                  color: t.feita ? _verde : (t.atrasada ? _vermelho : kAlnPrimary),
                ),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${t.top3 ? '⭐ ' : ''}${t.titulo}',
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
