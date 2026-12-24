import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/alinhamento_repository.dart';
import '../data/planner.dart';
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'planner_screen.dart';
import 'package:flow_os/core/widgets/flow_error_view.dart';

// Plano de ação ágil: OKR · Kanban · Sprints (SCRUM) · 12 Semanas · PDCA · Gemba Kaizen.

const _abas = ['okr', 'kanban', 'sprints', 'semanas', 'pdca', 'kaizen'];

Future<void> _acao(BuildContext context, WidgetRef ref, String nome, Map<String, dynamic> dados, {String? ok}) async {
  try {
    await ref.read(alinhamentoRepositoryProvider).plannerAcao(nome, dados);
    invalidarPlanner(ref);
    if (ok != null && context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ok)));
  } catch (e) {
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
  }
}

String _fmt(double v) => v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);

String _dataCurta(String? iso) =>
    iso == null || iso.length < 10 ? '—' : '${iso.substring(8, 10)}/${iso.substring(5, 7)}';

Widget _campo(TextEditingController c, String label, {String? hint, int linhas = 1, TextInputType? teclado}) => Padding(
  padding: const EdgeInsets.only(bottom: 10),
  child: TextField(
    controller: c,
    minLines: 1,
    maxLines: linhas,
    keyboardType: teclado,
    style: alnText(14),
    decoration: alnInputDecoration(label: label, hint: hint),
  ),
);

Future<bool> _dialogo(BuildContext context, String titulo, Widget conteudo, {String confirmar = 'Salvar'}) async =>
    await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kAlnSurface,
        title: Text(titulo, style: alnText(17, weight: FontWeight.w700)),
        content: SizedBox(width: 420, child: SingleChildScrollView(child: conteudo)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(confirmar)),
        ],
      ),
    ) ??
    false;

class PlanoAgilScreen extends ConsumerWidget {
  final String id;
  final String? aba;
  const PlanoAgilScreen({super.key, required this.id, this.aba});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(planoAgilProvider(id));
    final inicial = _abas.indexOf(aba ?? '').clamp(0, _abas.length - 1);
    return DefaultTabController(
      length: _abas.length,
      initialIndex: inicial,
      child: Scaffold(
        backgroundColor: kAlnBackground,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          iconTheme: const IconThemeData(color: Colors.white),
          title: Text(
            async.maybeWhen(data: (d) => '${d.plano['icone'] ?? '⚡'} ${d.titulo}', orElse: () => 'Plano de ação'),
            style: alnText(17, weight: FontWeight.w800),
          ),
          actions: [
            IconButton(
              tooltip: 'Detalhes do projeto',
              icon: const Icon(Icons.open_in_new_rounded, color: Colors.white),
              onPressed: () => context.push('/alinhamento/projetos/$id'),
            ),
          ],
          bottom: const TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            labelColor: Colors.white,
            unselectedLabelColor: kAlnTextSec,
            indicatorColor: kCorPlanner,
            tabs: [
              Tab(text: '🎯 OKR'),
              Tab(text: '🌊 Kanban'),
              Tab(text: '🏃 Sprints'),
              Tab(text: '🗓 12 Semanas'),
              Tab(text: '🔄 PDCA'),
              Tab(text: '🏭 Kaizen'),
            ],
          ),
        ),
        body: async.when(
          loading: () => const Center(child: CircularProgressIndicator(color: kAlnPrimary)),
          error: (e, _) => FlowErrorView(error: e, onRetry: () => ref.invalidate(planoAgilProvider(id))),
          data: (d) => TabBarView(
            children: [
              _OkrAba(d: d),
              _KanbanAba(d: d),
              _SprintsAba(d: d),
              _SemanasAba(d: d),
              _PdcaAba(d: d),
              _KaizenLista(kaizens: d.kaizens, projectId: d.id),
            ],
          ),
        ),
      ),
    );
  }
}

// ── 🎯 OKR ──

class _OkrAba extends ConsumerWidget {
  final PlanoAgil d;
  const _OkrAba({required this.d});

  Future<void> _novoKr(BuildContext context, WidgetRef ref) async {
    final t = TextEditingController();
    final ini = TextEditingController(text: '0');
    final alvo = TextEditingController();
    final un = TextEditingController();
    final ok = await _dialogo(
      context,
      'Novo resultado-chave',
      Column(
        children: [
          _campo(t, 'Resultado-chave', hint: 'Ex: 20 clientes ativos'),
          Row(
            children: [
              Expanded(child: _campo(ini, 'De', teclado: TextInputType.number)),
              const SizedBox(width: 8),
              Expanded(child: _campo(alvo, 'Para', teclado: TextInputType.number)),
              const SizedBox(width: 8),
              Expanded(child: _campo(un, 'Unidade')),
            ],
          ),
        ],
      ),
    );
    if (ok && context.mounted) {
      await _acao(context, ref, 'salvarKR', {
        'projectId': d.id,
        'titulo': t.text.trim(),
        'inicial': ini.text.trim(),
        'alvo': alvo.text.trim(),
        'unidade': un.text.trim(),
      });
    }
  }

  Future<void> _checkin(BuildContext context, WidgetRef ref, KeyResult k) async {
    final valor = TextEditingController(text: _fmt(k.atual));
    final nota = TextEditingController();
    var conf = k.confianca.toDouble().clamp(1, 10).toDouble();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          backgroundColor: kAlnSurface,
          title: Text('Check-in semanal', style: alnText(17, weight: FontWeight.w700)),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(k.titulo, style: alnText(13, color: kAlnTextSec)),
                const SizedBox(height: 10),
                _campo(
                  valor,
                  'Valor atual${k.unidade != null ? ' (${k.unidade})' : ''}',
                  teclado: TextInputType.number,
                ),
                Text('Confiança de bater o KR: ${conf.round()}/10', style: alnText(13)),
                Slider(
                  value: conf,
                  min: 1,
                  max: 10,
                  divisions: 9,
                  activeColor: kCorPlanner,
                  onChanged: (v) => setD(() => conf = v),
                ),
                _campo(nota, 'O que avançou / o que trava?', linhas: 3),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Registrar')),
          ],
        ),
      ),
    );
    if (ok == true && context.mounted) {
      await _acao(context, ref, 'checkinKR', {
        'id': k.id,
        'valor': valor.text.trim(),
        'confianca': conf.round(),
        'nota': nota.text.trim(),
      }, ok: '🎯 Check-in registrado');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final obj = d.plano['objetivo'] as String?;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 40),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: plannerCard(borda: kCorPlanner.withValues(alpha: 0.4)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'OBJETIVO',
                style: alnText(11, weight: FontWeight.w700, color: kCorPlanner, spacing: 1),
              ),
              const SizedBox(height: 4),
              Text(obj ?? d.titulo, style: alnText(17, weight: FontWeight.w700)),
              if (d.plano['porQueAgora'] != null) ...[
                const SizedBox(height: 6),
                Text('Por que agora: ${d.plano['porQueAgora']}', style: alnText(12.5, color: kAlnTextSec)),
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(child: plannerBarra(d.okr ?? 0, corPct(d.okr), altura: 8)),
                  const SizedBox(width: 10),
                  Text(
                    d.okr == null ? '—' : '${d.okr}%',
                    style: alnText(16, weight: FontWeight.w900, color: corPct(d.okr)),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text('OKR saudável: 70% já é excelente — metas devem esticar.', style: alnText(11, color: kAlnTextSec)),
            ],
          ),
        ),
        const SizedBox(height: 14),
        for (final k in d.krs)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => _checkin(context, ref, k),
              onLongPress: () async {
                final ok = await _dialogo(
                  context,
                  'Excluir KR?',
                  Text(k.titulo, style: alnText(14)),
                  confirmar: 'Excluir',
                );
                if (ok && context.mounted) await _acao(context, ref, 'excluirKR', {'id': k.id});
              },
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: plannerCard(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(k.titulo, style: alnText(14, weight: FontWeight.w600)),
                        ),
                        Text(
                          '${k.progresso}%',
                          style: alnText(14, weight: FontWeight.w800, color: corPct(k.progresso)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    plannerBarra(k.progresso, corPct(k.progresso)),
                    const SizedBox(height: 6),
                    Text(
                      '${_fmt(k.atual)} de ${_fmt(k.alvo)} ${k.unidade ?? ''} (início ${_fmt(k.inicial)}) · confiança ${k.confianca}/10',
                      style: alnText(12, color: kAlnTextSec),
                    ),
                    if (k.checkins.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        'Check-ins: ${k.checkins.reversed.map((c) => '${_dataCurta(c['data'] as String?)} → ${c['valor']}').join(' · ')}',
                        style: alnText(11, color: kAlnTextSec),
                      ),
                    ] else
                      Text('Toque para o primeiro check-in.', style: alnText(11, color: kAlnGold)),
                  ],
                ),
              ),
            ),
          ),
        if (d.krs.length < 5)
          OutlinedButton.icon(
            onPressed: () => _novoKr(context, ref),
            icon: const Icon(Icons.add_rounded),
            label: const Text('Resultado-chave'),
          ),
      ],
    );
  }
}

// ── 🌊 Kanban ──

class _KanbanAba extends ConsumerStatefulWidget {
  final PlanoAgil d;
  const _KanbanAba({required this.d});

  @override
  ConsumerState<_KanbanAba> createState() => _KanbanAbaState();
}

class _KanbanAbaState extends ConsumerState<_KanbanAba> {
  bool _soSprint = true;

  Future<void> _nova() async {
    final t = TextEditingController();
    var pts = 2;
    var naSprint = widget.d.sprintAtiva != null;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          backgroundColor: kAlnSurface,
          title: Text('Nova tarefa', style: alnText(17, weight: FontWeight.w700)),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _campo(t, 'Tarefa'),
                Wrap(
                  spacing: 6,
                  children: [
                    for (final p in kPontos)
                      ChoiceChip(
                        selected: pts == p,
                        showCheckmark: false,
                        label: Text('$p'),
                        onSelected: (_) => setD(() => pts = p),
                      ),
                  ],
                ),
                if (widget.d.sprintAtiva != null)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: naSprint,
                    onChanged: (v) => setD(() => naSprint = v),
                    title: Text('Entrar na ${widget.d.sprintAtiva!.titulo}', style: alnText(13.5)),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Adicionar')),
          ],
        ),
      ),
    );
    if (ok == true && mounted) {
      await _acao(context, ref, 'salvarTarefaAgil', {
        'projectId': widget.d.id,
        'titulo': t.text.trim(),
        'pontos': pts,
        'sprintId': naSprint ? widget.d.sprintAtiva?.id : null,
      });
    }
  }

  Future<void> _mover(TarefaAgil t, String coluna) async {
    if (t.coluna == coluna) return;
    final emAndamento = widget.d.tarefas.where((x) => x.coluna == 'em_andamento').length;
    if (coluna == 'em_andamento' && emAndamento >= widget.d.wipLimite && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('🌊 Limite de WIP (${widget.d.wipLimite}) atingido: termine algo antes de começar outra.'),
        ),
      );
    }
    await _acao(context, ref, 'moverTarefa', {
      'id': t.id,
      'status': coluna,
    }, ok: coluna == 'feito' ? '✅ Entregue!' : null);
  }

  @override
  Widget build(BuildContext context) {
    final sprint = widget.d.sprintAtiva;
    final tarefas = widget.d.tarefas.where((t) => !_soSprint || sprint == null || t.sprintId == sprint.id).toList();
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
          child: Row(
            children: [
              if (sprint != null)
                FilterChip(
                  selected: _soSprint,
                  showCheckmark: false,
                  label: Text(_soSprint ? '🏃 ${sprint.titulo}' : 'Todo o backlog'),
                  onSelected: (v) => setState(() => _soSprint = v),
                ),
              const Spacer(),
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: kCorPlanner, foregroundColor: Colors.black),
                onPressed: _nova,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Tarefa'),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Text(
            'Segure e arraste o cartão entre colunas (ou toque para mover).',
            style: alnText(11, color: kAlnTextSec),
          ),
        ),
        Expanded(
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
            children: [
              for (final (api, label, cor) in kColunas)
                _Coluna(
                  api: api,
                  label: label,
                  cor: Color(cor),
                  tarefas: tarefas.where((t) => t.coluna == api).toList(),
                  limite: api == 'em_andamento' ? widget.d.wipLimite : null,
                  onMover: _mover,
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Coluna extends StatelessWidget {
  final String api;
  final String label;
  final Color cor;
  final List<TarefaAgil> tarefas;
  final int? limite;
  final Future<void> Function(TarefaAgil, String) onMover;
  const _Coluna({
    required this.api,
    required this.label,
    required this.cor,
    required this.tarefas,
    this.limite,
    required this.onMover,
  });

  @override
  Widget build(BuildContext context) {
    final estourou = limite != null && tarefas.length > limite!;
    final pts = tarefas.fold<int>(0, (s, t) => s + (t.pontos ?? 1));
    return DragTarget<TarefaAgil>(
      onAcceptWithDetails: (det) => onMover(det.data, api),
      builder: (context, cand, _) => Container(
        width: 250,
        margin: const EdgeInsets.symmetric(horizontal: 4),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: cand.isNotEmpty ? cor.withValues(alpha: 0.12) : kAlnSurface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: estourou ? const Color(0xFFF87171) : kAlnBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    style: alnText(13.5, weight: FontWeight.w700, color: cor),
                  ),
                ),
                Text(
                  limite != null ? '${tarefas.length}/$limite' : '${tarefas.length}',
                  style: alnText(12, weight: FontWeight.w700, color: estourou ? const Color(0xFFF87171) : kAlnTextSec),
                ),
              ],
            ),
            Text('$pts pts', style: alnText(11, color: kAlnTextSec)),
            const SizedBox(height: 8),
            Expanded(
              child: ListView(
                children: [
                  for (final t in tarefas)
                    LongPressDraggable<TarefaAgil>(
                      data: t,
                      feedback: Material(
                        color: Colors.transparent,
                        child: SizedBox(width: 230, child: _Cartao(t: t, arrastando: true)),
                      ),
                      childWhenDragging: Opacity(opacity: 0.3, child: _Cartao(t: t)),
                      child: GestureDetector(
                        onTap: () async {
                          final destino = await showModalBottomSheet<String>(
                            context: context,
                            backgroundColor: kAlnSurface,
                            builder: (ctx) => SafeArea(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Padding(
                                    padding: const EdgeInsets.all(14),
                                    child: Text(t.titulo, style: alnText(15, weight: FontWeight.w700)),
                                  ),
                                  for (final (a, l, _) in kColunas)
                                    if (a != t.coluna)
                                      ListTile(
                                        title: Text('Mover para $l', style: alnText(14)),
                                        onTap: () => Navigator.pop(ctx, a),
                                      ),
                                  ListTile(
                                    title: Text('Remover do plano', style: alnText(14, color: const Color(0xFFF87171))),
                                    onTap: () => Navigator.pop(ctx, '_excluir'),
                                  ),
                                ],
                              ),
                            ),
                          );
                          if (destino == null) return;
                          if (destino == '_excluir') {
                            if (context.mounted) {
                              final ref = ProviderScope.containerOf(context);
                              await ref.read(alinhamentoRepositoryProvider).plannerAcao('excluirTarefaAgil', {
                                'id': t.id,
                              });
                              ref.invalidate(planoAgilProvider);
                              ref.invalidate(plannerProvider);
                            }
                          } else {
                            await onMover(t, destino);
                          }
                        },
                        child: _Cartao(t: t),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Cartao extends StatelessWidget {
  final TarefaAgil t;
  final bool arrastando;
  const _Cartao({required this.t, this.arrastando = false});

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 8),
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      color: kAlnSurfaceAlt,
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: arrastando ? kCorPlanner : kAlnBorder),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (t.vital)
          const Padding(
            padding: EdgeInsets.only(right: 4),
            child: Text('⭐', style: TextStyle(fontSize: 12)),
          ),
        Expanded(
          child: Text(t.titulo, style: alnText(13, color: t.coluna == 'feito' ? kAlnTextSec : Colors.white)),
        ),
        if (t.pontos != null)
          Container(
            margin: const EdgeInsets.only(left: 6),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: kCorPlanner.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              '${t.pontos}',
              style: alnText(11, weight: FontWeight.w700, color: kCorPlanner),
            ),
          ),
      ],
    ),
  );
}

// ── 🏃 Sprints ──

class _SprintsAba extends ConsumerWidget {
  final PlanoAgil d;
  const _SprintsAba({required this.d});

  Future<void> _novaSprint(BuildContext context, WidgetRef ref) async {
    final meta = TextEditingController();
    final backlog = d.tarefas.where((t) => t.sprintId == null && t.coluna != 'feito').toList();
    final sel = <String>{for (final t in backlog.take(6)) t.id};
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          backgroundColor: kAlnSurface,
          title: Text('Sprint planning', style: alnText(17, weight: FontWeight.w700)),
          content: SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _campo(meta, 'Meta da sprint', hint: 'O que estará pronto no fim?', linhas: 2),
                  Text(
                    'Do backlog para a sprint (${sel.length} · ${backlog.where((t) => sel.contains(t.id)).fold<int>(0, (s, t) => s + (t.pontos ?? 1))} pts)',
                    style: alnText(13, weight: FontWeight.w600),
                  ),
                  for (final t in backlog)
                    CheckboxListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      value: sel.contains(t.id),
                      onChanged: (v) => setD(() => v == true ? sel.add(t.id) : sel.remove(t.id)),
                      title: Text('${t.titulo}${t.pontos != null ? ' · ${t.pontos} pts' : ''}', style: alnText(13)),
                    ),
                  if (backlog.isEmpty)
                    Text('Backlog vazio: adicione tarefas no Kanban.', style: alnText(12.5, color: kAlnTextSec)),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Iniciar sprint')),
          ],
        ),
      ),
    );
    if (ok == true && context.mounted) {
      await _acao(context, ref, 'criarSprint', {
        'projectId': d.id,
        'metaSprint': meta.text.trim(),
        'tarefaIds': sel.toList(),
      }, ok: '🏃 Sprint iniciada');
    }
  }

  Future<void> _fechar(BuildContext context, WidgetRef ref, Sprint s) async {
    final bom = TextEditingController();
    final melhorar = TextEditingController();
    final acao = TextEditingController();
    final proxima = TextEditingController();
    var abrir = true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          backgroundColor: kAlnSurface,
          title: Text('Retrospectiva · ${s.titulo}', style: alnText(17, weight: FontWeight.w700)),
          content: SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Entregue: ${s.pontosFeitos}/${s.pontos} pts (${s.feitas}/${s.tarefas} tarefas). O que não terminou volta ao backlog.',
                    style: alnText(12.5, color: kAlnTextSec),
                  ),
                  const SizedBox(height: 10),
                  _campo(bom, '😀 O que foi bem?', linhas: 2),
                  _campo(melhorar, '🤔 O que pode melhorar?', linhas: 2),
                  _campo(acao, '🎯 1 ação de melhoria (vira um Kaizen)', linhas: 2),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: abrir,
                    onChanged: (v) => setD(() => abrir = v),
                    title: Text('Abrir a próxima sprint', style: alnText(13.5)),
                  ),
                  if (abrir) _campo(proxima, 'Meta da próxima sprint', linhas: 2),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Fechar sprint')),
          ],
        ),
      ),
    );
    if (ok == true && context.mounted) {
      await _acao(context, ref, 'fecharSprint', {
        'id': s.id,
        'retroBom': bom.text.trim(),
        'retroMelhorar': melhorar.text.trim(),
        'retroAcao': acao.text.trim(),
        'abrirProxima': abrir,
        'proximaMeta': proxima.text.trim(),
      }, ok: '✅ Sprint fechada');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ativa = d.sprintAtiva;
    final fechadas = d.sprints.where((s) => s.concluido).toList();
    final maxPts = fechadas.fold<int>(1, (m, s) => s.pontosFeitos > m ? s.pontosFeitos : m);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 40),
      children: [
        if (ativa != null)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: plannerCard(borda: kCorPlanner.withValues(alpha: 0.5)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text('🏃 ${ativa.titulo}', style: alnText(16, weight: FontWeight.w800)),
                    const Spacer(),
                    Text(
                      '${_dataCurta(ativa.data)} → ${_dataCurta(ativa.dataFim)}',
                      style: alnText(12, color: ativa.atrasada ? const Color(0xFFF87171) : kAlnTextSec),
                    ),
                  ],
                ),
                if (ativa.metaSprint != null) ...[
                  const SizedBox(height: 6),
                  Text('Meta: ${ativa.metaSprint}', style: alnText(13.5)),
                ],
                const SizedBox(height: 10),
                plannerBarra(ativa.progresso, kCorPlanner, altura: 8),
                const SizedBox(height: 6),
                Text(
                  '${ativa.pontosFeitos}/${ativa.pontos} pts · ${ativa.feitas}/${ativa.tarefas} tarefas'
                  '${ativa.atrasada ? ' · ⏰ prazo passou: faça a retrospectiva' : ''}',
                  style: alnText(12, color: kAlnTextSec),
                ),
                const SizedBox(height: 10),
                FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: kCorPlanner, foregroundColor: Colors.black),
                  onPressed: () => _fechar(context, ref, ativa),
                  icon: const Icon(Icons.flag_rounded, size: 18),
                  label: const Text('Fechar com retrospectiva'),
                ),
              ],
            ),
          )
        else
          Container(
            padding: const EdgeInsets.all(16),
            decoration: plannerCard(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Nenhuma sprint ativa', style: alnText(15, weight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text(
                  'Escolha o que entra, defina a meta e trabalhe em ciclos curtos.',
                  style: alnText(12.5, color: kAlnTextSec),
                ),
                const SizedBox(height: 10),
                FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: kCorPlanner, foregroundColor: Colors.black),
                  onPressed: () => _novaSprint(context, ref),
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: const Text('Sprint planning'),
                ),
              ],
            ),
          ),
        if (fechadas.isNotEmpty) ...[
          const SizedBox(height: 20),
          Text(
            '📈 Velocidade${d.metricas['velocidade'] != null ? ' · média ${d.metricas['velocidade']} pts' : ''}',
            style: alnText(15, weight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          for (final s in fechadas)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(12),
              decoration: plannerCard(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      SizedBox(
                        width: 80,
                        child: Text(s.titulo, style: alnText(13, weight: FontWeight.w600)),
                      ),
                      Expanded(child: plannerBarra((s.pontosFeitos * 100 / maxPts).round(), kCorPlanner)),
                      const SizedBox(width: 8),
                      Text('${s.pontosFeitos} pts', style: alnText(12, weight: FontWeight.w700)),
                    ],
                  ),
                  if (s.metaSprint != null) Text('Meta: ${s.metaSprint}', style: alnText(11.5, color: kAlnTextSec)),
                  if (s.retroBom != null) Text('😀 ${s.retroBom}', style: alnText(11.5, color: kAlnTextSec)),
                  if (s.retroMelhorar != null) Text('🤔 ${s.retroMelhorar}', style: alnText(11.5, color: kAlnTextSec)),
                  if (s.retroAcao != null) Text('🎯 ${s.retroAcao}', style: alnText(11.5, color: kAlnTextSec)),
                ],
              ),
            ),
        ],
      ],
    );
  }
}

// ── 🗓 12 Semanas ──

class _SemanasAba extends StatelessWidget {
  final PlanoAgil d;
  const _SemanasAba({required this.d});

  @override
  Widget build(BuildContext context) {
    final passadas = d.semanas.where((s) => !s.futura && s.score != null).toList();
    final media = passadas.isEmpty ? null : (passadas.fold<int>(0, (a, s) => a + s.score!) / passadas.length).round();
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 40),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: plannerCard(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                d.semana == 0 ? 'O plano ainda não começou' : 'Semana ${d.semana} de 12',
                style: alnText(16, weight: FontWeight.w800),
              ),
              const SizedBox(height: 4),
              Text(
                'Execução média: ${media == null ? '—' : '$media%'} · alvo 85% do planejado em cada semana. '
                'Dê data às tarefas para planejar a semana.',
                style: alnText(12.5, color: kAlnTextSec),
              ),
              const SizedBox(height: 14),
              GridView.count(
                crossAxisCount: 6,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                children: [
                  for (final s in d.semanas)
                    Container(
                      decoration: BoxDecoration(
                        color: s.futura
                            ? kAlnSurfaceAlt
                            : corPct(s.score).withValues(alpha: s.score == null ? 0.12 : 0.28),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: s.semana == d.semana ? kCorPlanner : Colors.transparent, width: 2),
                      ),
                      alignment: Alignment.center,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('S${s.semana}', style: alnText(11, color: kAlnTextSec)),
                          Text(
                            s.futura ? '·' : (s.score == null ? '—' : '${s.score}%'),
                            style: alnText(13, weight: FontWeight.w800),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        for (final s in d.semanas.where((s) => !s.futura).toList().reversed)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              children: [
                SizedBox(
                  width: 44,
                  child: Text('S${s.semana}', style: alnText(12.5, weight: FontWeight.w700)),
                ),
                Expanded(child: plannerBarra(s.score ?? 0, corPct(s.score))),
                const SizedBox(width: 8),
                Text('${s.feitas} feitas · ${s.planejadas} plan.', style: alnText(11.5, color: kAlnTextSec)),
              ],
            ),
          ),
      ],
    );
  }
}

// ── 🔄 PDCA ──

class _PdcaAba extends ConsumerWidget {
  final PlanoAgil d;
  const _PdcaAba({required this.d});

  Future<void> _editar(BuildContext context, WidgetRef ref, CicloPdca? c) async {
    final titulo = TextEditingController(text: c?.titulo);
    final problema = TextEditingController(text: c?.problema);
    final hipotese = TextEditingController(text: c?.hipotese);
    final plano = TextEditingController(text: c?.plano);
    final execucao = TextEditingController(text: c?.execucao);
    final resultado = TextEditingController(text: c?.resultado);
    final aprendizado = TextEditingController(text: c?.aprendizado);
    final ok = await _dialogo(
      context,
      c == null ? 'Novo ciclo PDCA' : c.titulo,
      Column(
        children: [
          if (c == null) _campo(titulo, 'Título (opcional)'),
          _campo(problema, 'P · Problema / gargalo', linhas: 3),
          _campo(hipotese, 'P · Hipótese (se X, então Y)', linhas: 3),
          _campo(plano, 'P · O que vou testar', linhas: 3),
          _campo(execucao, 'D · O que fiz', linhas: 3),
          _campo(resultado, 'C · Resultado (dados)', linhas: 3),
          _campo(aprendizado, 'A · Aprendizado / ajuste', linhas: 3),
        ],
      ),
    );
    if (ok && context.mounted) {
      await _acao(context, ref, 'salvarPdca', {
        'id': ?c?.id,
        'projectId': d.id,
        'titulo': titulo.text.trim(),
        'problema': problema.text.trim(),
        'hipotese': hipotese.text.trim(),
        'plano': plano.text.trim(),
        'execucao': execucao.text.trim(),
        'resultado': resultado.text.trim(),
        'aprendizado': aprendizado.text.trim(),
      });
    }
  }

  Future<void> _avancar(BuildContext context, WidgetRef ref, CicloPdca c) async {
    var padronizar = false;
    if (c.fase == 'act') {
      final escolha = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: kAlnSurface,
          title: Text('Concluir o ciclo', style: alnText(17, weight: FontWeight.w700)),
          content: Text(
            'Funcionou? Padronize (vira o novo jeito de fazer). Não funcionou ou dá para melhorar? Gire um novo ciclo a partir do aprendizado.',
            style: alnText(13.5),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, 'girar'), child: const Text('🔄 Girar novo ciclo')),
            FilledButton(onPressed: () => Navigator.pop(ctx, 'padronizar'), child: const Text('📐 Padronizar')),
          ],
        ),
      );
      if (escolha == null) return;
      padronizar = escolha == 'padronizar';
    }
    if (context.mounted) await _acao(context, ref, 'avancarPdca', {'id': c.id, 'padronizar': padronizar});
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => ListView(
    padding: const EdgeInsets.fromLTRB(20, 16, 20, 40),
    children: [
      Text(
        'Melhoria contínua: cada ciclo testa uma hipótese e termina em padrão ou em novo ciclo.',
        style: alnText(12.5, color: kAlnTextSec),
      ),
      const SizedBox(height: 12),
      for (final c in d.pdcas) ...[
        _CicloCard(c: c, onEditar: () => _editar(context, ref, c), onAvancar: () => _avancar(context, ref, c)),
        const SizedBox(height: 10),
      ],
      OutlinedButton.icon(
        onPressed: () => _editar(context, ref, null),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Novo ciclo PDCA'),
      ),
    ],
  );
}

class _CicloCard extends StatelessWidget {
  final CicloPdca c;
  final VoidCallback onEditar;
  final VoidCallback onAvancar;
  const _CicloCard({required this.c, required this.onEditar, required this.onAvancar});

  @override
  Widget build(BuildContext context) {
    final idx = kFasesPdca.indexWhere((f) => f.$1 == c.fase);
    final feito = c.fase == 'feito';
    final proxima = !feito && idx + 1 < kFasesPdca.length ? kFasesPdca[idx + 1] : null;
    String? campoDa(String f) => switch (f) {
      'plan' => [c.problema, c.hipotese, c.plano].whereType<String>().join(' · '),
      'do' => c.execucao,
      'check' => c.resultado,
      _ => c.aprendizado,
    };
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onEditar,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: plannerCard(borda: feito ? null : Color(kFasesPdca[idx < 0 ? 0 : idx].$4).withValues(alpha: 0.5)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(c.titulo, style: alnText(15, weight: FontWeight.w700)),
                ),
                if (feito)
                  Text(c.padronizado ? '📐 Padronizado' : '✅ Concluído', style: alnText(12, color: kAlnTextSec)),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                for (var i = 0; i < 4; i++) ...[
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      decoration: BoxDecoration(
                        color: (i < idx || feito)
                            ? Color(kFasesPdca[i].$4).withValues(alpha: 0.3)
                            : (i == idx ? Color(kFasesPdca[i].$4) : kAlnSurfaceAlt),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        kFasesPdca[i].$2,
                        style: alnText(
                          12,
                          weight: FontWeight.w700,
                          color: i == idx && !feito ? Colors.black : Colors.white,
                        ),
                      ),
                    ),
                  ),
                  if (i < 3) const SizedBox(width: 4),
                ],
              ],
            ),
            const SizedBox(height: 8),
            for (final f in const ['plan', 'do', 'check', 'act'])
              if ((campoDa(f) ?? '').isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    '${f[0].toUpperCase()} · ${campoDa(f)}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: alnText(12, color: kAlnTextSec),
                  ),
                ),
            if (!feito && idx >= 0) ...[
              const SizedBox(height: 6),
              Text(kFasesPdca[idx].$3, style: alnText(11.5, color: Color(kFasesPdca[idx].$4))),
            ],
            if (proxima != null)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: onAvancar,
                  child: Text(proxima.$1 == 'feito' ? 'Concluir ciclo' : 'Avançar para ${proxima.$2} →'),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ── 🏭 Gemba Kaizen ──

Future<void> abrirKaizen(
  BuildContext context,
  WidgetRef ref, {
  Kaizen? k,
  String? projectId,
  List<({String id, String titulo})> projetos = const [],
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  backgroundColor: kAlnSurface,
  builder: (_) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
    child: _KaizenForm(k: k, projectId: projectId ?? k?.projectId, projetos: projetos),
  ),
);

class _KaizenForm extends ConsumerStatefulWidget {
  final Kaizen? k;
  final String? projectId;
  final List<({String id, String titulo})> projetos;
  const _KaizenForm({this.k, this.projectId, this.projetos = const []});

  @override
  ConsumerState<_KaizenForm> createState() => _KaizenFormState();
}

class _KaizenFormState extends ConsumerState<_KaizenForm> {
  Kaizen? get k => widget.k;
  late final _titulo = TextEditingController(text: k?.titulo);
  late final _gemba = TextEditingController(text: k?.gemba);
  late final _obs = TextEditingController(text: k?.observacao);
  late final _causa = TextEditingController(text: k?.causaRaiz);
  late final _contra = TextEditingController(text: k?.contramedida);
  late final _min = TextEditingController(text: k?.minutosGanhos?.toString());
  late final List<TextEditingController> _porques = [
    for (var i = 0; i < 5; i++) TextEditingController(text: (k?.porques.length ?? 0) > i ? k!.porques[i] : null),
  ];
  late String? _desperdicio = k?.desperdicio;
  late String _status = k?.status ?? 'ideia';
  late String? _projeto = widget.projectId;

  @override
  void dispose() {
    for (final c in [_titulo, _gemba, _obs, _causa, _contra, _min, ..._porques]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _salvar() async {
    if (_titulo.text.trim().isEmpty) return;
    await _acao(context, ref, 'salvarKaizen', {
      'id': ?k?.id,
      'projectId': _projeto,
      'titulo': _titulo.text.trim(),
      'gemba': _gemba.text.trim(),
      'observacao': _obs.text.trim(),
      'desperdicio': _desperdicio,
      'porques': [for (final p in _porques) p.text.trim()],
      'causaRaiz': _causa.text.trim(),
      'contramedida': _contra.text.trim(),
      'minutosGanhos': _min.text.trim(),
      'status': _status,
    }, ok: '🏭 Kaizen salvo');
    if (mounted) Navigator.of(context).pop();
  }

  Widget _chips(List<(String, String)> ops, String? atual, ValueChanged<String> on) => Wrap(
    spacing: 6,
    runSpacing: 6,
    children: [
      for (final (a, l) in ops)
        ChoiceChip(selected: atual == a, showCheckmark: false, label: Text(l), onSelected: (_) => on(a)),
    ],
  );

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(k == null ? '🏭 Novo Kaizen' : '🏭 Kaizen', style: alnText(18, weight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text(
            'Gemba: vá onde o trabalho acontece, observe os fatos e elimine o desperdício.',
            style: alnText(12, color: kAlnTextSec),
          ),
          const SizedBox(height: 12),
          _campo(_titulo, 'Melhoria', hint: 'Ex: Responder e-mails só 2× ao dia'),
          _campo(_gemba, '📍 Gemba (onde observei)', hint: 'Ex: Minha manhã de trabalho, caixa de entrada'),
          _campo(_obs, '👀 O que vi (fatos, não opiniões)', linhas: 3),
          Text('Desperdício (muda)', style: alnText(13, weight: FontWeight.w600)),
          const SizedBox(height: 6),
          _chips(kDesperdicios, _desperdicio, (v) => setState(() => _desperdicio = _desperdicio == v ? null : v)),
          const SizedBox(height: 14),
          Text('5 porquês', style: alnText(13, weight: FontWeight.w600)),
          const SizedBox(height: 6),
          for (var i = 0; i < 5; i++) _campo(_porques[i], 'Por quê? ${i + 1}'),
          _campo(_causa, '🌱 Causa raiz', linhas: 2),
          _campo(_contra, '🛠 Contramedida', linhas: 2),
          _campo(_min, '⏱ Minutos ganhos por semana', teclado: TextInputType.number),
          Text('Status', style: alnText(13, weight: FontWeight.w600)),
          const SizedBox(height: 6),
          _chips(kStatusKaizen, _status, (v) => setState(() => _status = v)),
          if (widget.projetos.isNotEmpty) ...[
            const SizedBox(height: 14),
            Text('Plano de ação', style: alnText(13, weight: FontWeight.w600)),
            const SizedBox(height: 6),
            _chips(
              [for (final p in widget.projetos) (p.id, p.titulo)],
              _projeto,
              (v) => setState(() => _projeto = _projeto == v ? null : v),
            ),
          ],
          const SizedBox(height: 18),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: kCorPlanner,
              foregroundColor: Colors.black,
              minimumSize: const Size.fromHeight(48),
            ),
            onPressed: _salvar,
            child: const Text('Salvar kaizen'),
          ),
          if (k != null)
            TextButton(
              onPressed: () async {
                await _acao(context, ref, 'excluirKaizen', {'id': k!.id});
                if (context.mounted) Navigator.of(context).pop();
              },
              child: const Text('Excluir', style: TextStyle(color: Color(0xFFF87171))),
            ),
        ],
      ),
    ),
  );
}

class _KaizenLista extends ConsumerWidget {
  final List<Kaizen> kaizens;
  final String? projectId;
  final List<({String id, String titulo})> projetos;
  const _KaizenLista({required this.kaizens, this.projectId, this.projetos = const []});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final minutos = kaizens
        .where((k) => k.status == 'implementado' || k.status == 'padronizado')
        .fold<int>(0, (s, k) => s + (k.minutosGanhos ?? 0));
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 40),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '${kaizens.length} kaizen(s) · $minutos min/semana economizados',
                style: alnText(13, color: kAlnTextSec),
              ),
            ),
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: kCorPlanner, foregroundColor: Colors.black),
              onPressed: () => abrirKaizen(context, ref, projectId: projectId, projetos: projetos),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Kaizen'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (kaizens.isEmpty)
          Text(
            'Pequenas melhorias todo dia somam muito. Comece observando onde você espera, refaz ou troca de contexto.',
            style: alnText(13, color: kAlnTextSec),
          ),
        for (final k in kaizens)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => abrirKaizen(context, ref, k: k, projetos: projetos),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: plannerCard(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(k.titulo, style: alnText(14, weight: FontWeight.w600)),
                        ),
                        Text(rotuloPlanner(kStatusKaizen, k.status), style: alnText(11.5, color: kAlnTextSec)),
                      ],
                    ),
                    Text(
                      [
                        if (k.desperdicio != null) rotuloPlanner(kDesperdicios, k.desperdicio),
                        if (k.minutosGanhos != null) '⏱ ${k.minutosGanhos} min/sem',
                        ?k.projeto,
                      ].join(' · '),
                      style: alnText(11.5, color: kAlnTextSec),
                    ),
                    if (k.causaRaiz != null) Text('🌱 ${k.causaRaiz}', style: alnText(12, color: kAlnTextSec)),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class KaizenScreen extends ConsumerWidget {
  const KaizenScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    backgroundColor: kAlnBackground,
    appBar: AppBar(
      backgroundColor: Colors.transparent,
      elevation: 0,
      iconTheme: const IconThemeData(color: Colors.white),
      title: Text('🏭 Gemba Kaizen', style: alnText(18, weight: FontWeight.w800)),
    ),
    body: ref
        .watch(kaizensProvider)
        .when(
          loading: () => const Center(child: CircularProgressIndicator(color: kAlnPrimary)),
          error: (e, _) => FlowErrorView(error: e, onRetry: () => ref.invalidate(kaizensProvider)),
          data: (d) => AlnCentro(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final (a, l) in kDesperdicios)
                      if ((d.porDesperdicio[a] ?? 0) > 0)
                        Chip(
                          backgroundColor: kAlnSurfaceAlt,
                          side: const BorderSide(color: kAlnBorder),
                          label: Text('$l · ${d.porDesperdicio[a]}', style: alnText(11.5)),
                        ),
                  ],
                ),
                Expanded(
                  child: _KaizenLista(kaizens: d.kaizens, projetos: d.projetos),
                ),
              ],
            ),
          ),
        ),
  );
}
