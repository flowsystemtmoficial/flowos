import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/alinhamento_repository.dart';
import '../data/trimestre.dart';
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'package:flow_os/core/widgets/flow_error_view.dart';

// Planejamento Trimestral (12 semanas) 📅
// 1. Liste os projetos por ordem de prioridade  2. Calcule a expectativa de tempo  3. Decida o foco semanal e proteja os blocos.
// 🚨 Não crie projetos demais em um trimestre.  ↔ Revisão de Ciclos: planejado × executado.

const _verde = Color(0xFF10B981);
const _vermelho = Color(0xFFF87171);
const _azul = Color(0xFF2563EB);
const _corLongo = Color(0xFF14B8A6);
const _corCurto = Color(0xFFEA580C);
const _corExp = Color(0xFFEAB308);
const _colProjeto = 190.0;
const _colExp = 92.0;
const _colSemana = 64.0;

BoxDecoration _card({Color? borda}) => BoxDecoration(
  color: kAlnSurface,
  borderRadius: BorderRadius.circular(16),
  border: Border.all(color: borda ?? kAlnBorder),
);

String _ddmm(String iso) => iso.length < 10 ? iso : '${iso.substring(8, 10)}/${iso.substring(5, 7)}';

class TrimestreScreen extends ConsumerStatefulWidget {
  final String cicloId;
  const TrimestreScreen({super.key, this.cicloId = ''});

  @override
  ConsumerState<TrimestreScreen> createState() => _TrimestreScreenState();
}

class _TrimestreScreenState extends ConsumerState<TrimestreScreen> {
  late String _ciclo = widget.cicloId;

  Future<void> _acao(String nome, Map<String, dynamic> dados, {String? ok}) async {
    try {
      await ref.read(alinhamentoRepositoryProvider).acaoDia(nome, dados);
      ref.invalidate(planejamentoTrimestralProvider);
      ref.invalidate(planejamentoSemanalProvider);
      ref.invalidate(ciclosResultadosProvider);
      ref.invalidate(plannerProvider);
      if (ok != null && mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ok)));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  Future<({int? min, int? max})?> _pedirExpectativa(String titulo, {int? min, int? max}) async {
    var a = (min ?? 4).toDouble();
    var b = (max ?? min ?? 4).toDouble();
    return showDialog<({int? min, int? max})>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          backgroundColor: kAlnSurface,
          title: Text('⏱ Expectativa · $titulo', style: alnText(16, weight: FontWeight.w700)),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Quantas semanas de foco este projeto precisa para dar bons resultados?',
                  style: alnText(12.5, color: kAlnTextSec),
                ),
                const SizedBox(height: 10),
                Text(
                  a.round() == b.round() ? '${a.round()} semana(s)' : '${a.round()}–${b.round()} semanas',
                  style: alnText(18, weight: FontWeight.w900, color: _corExp),
                ),
                RangeSlider(
                  values: RangeValues(a, b),
                  min: 1,
                  max: 12,
                  divisions: 11,
                  activeColor: _corExp,
                  onChanged: (v) => setD(() {
                    a = v.start;
                    b = v.end;
                  }),
                ),
                Text('12 = o trimestre inteiro.', style: alnText(11.5, color: kAlnTextSec)),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, (min: a.round(), max: b.round())),
              child: const Text('Salvar'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _adicionar(PlanejamentoTrimestral p) async {
    if (p.candidatos.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Todos os planos ativos já estão no trimestre. Crie um no Planner.')),
      );
      return;
    }
    if (p.projetos.length >= (p.carga['maxProjetos'] as num? ?? 6)) {
      final seguir = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: kAlnSurface,
          title: Text('🚨 Projetos demais', style: alnText(17, weight: FontWeight.w700)),
          content: Text(
            'Você já tem ${p.projetos.length} projetos neste trimestre. Mais um dilui o foco. Quer mesmo adicionar?',
            style: alnText(13.5),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Não, manter o foco')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Adicionar mesmo assim')),
          ],
        ),
      );
      if (seguir != true || !mounted) return;
    }
    final escolhido = await showModalBottomSheet<({String id, String titulo, String? icone})>(
      context: context,
      backgroundColor: kAlnSurface,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            Padding(
              padding: const EdgeInsets.all(14),
              child: Text('Adicionar plano ao trimestre', style: alnText(15, weight: FontWeight.w700)),
            ),
            for (final c in p.candidatos)
              ListTile(
                leading: Text(c.icone ?? '✅', style: const TextStyle(fontSize: 18)),
                title: Text(c.titulo, style: alnText(14)),
                onTap: () => Navigator.pop(ctx, c),
              ),
          ],
        ),
      ),
    );
    if (escolhido == null || !mounted) return;
    final exp = await _pedirExpectativa(escolhido.titulo);
    if (exp == null) return;
    await _acao('adicionarProjetoTrimestre', {
      'cicloId': p.cicloId,
      'projectId': escolhido.id,
      'expectativaMin': exp.min,
      'expectativaMax': exp.max,
    });
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(planejamentoTrimestralProvider(_ciclo));
    return AlnScaffold(
      backgroundColor: kAlnBackground,
      bottomNavigationBar: const AlnBottomNav(index: AlnBottomNav.revisao),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text('📅 Planejamento Trimestral', style: alnText(18, weight: FontWeight.w800)),
        actions: [
          IconButton(
            tooltip: 'Revisão trimestral (KPIs)',
            icon: const Icon(Icons.insights_rounded, color: Colors.white),
            onPressed: () => context.push('/alinhamento/trimestre/revisao${_ciclo.isEmpty ? '' : '?ciclo=$_ciclo'}'),
          ),
          IconButton(
            tooltip: 'Ciclos de revisão',
            icon: const Icon(Icons.track_changes_rounded, color: Colors.white),
            onPressed: () => context.push('/alinhamento/revisao'),
          ),
        ],
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator(color: kAlnPrimary)),
        error: (e, _) => FlowErrorView(error: e, onRetry: () => ref.invalidate(planejamentoTrimestralProvider(_ciclo))),
        data: (p) {
          if (p.ciclo == null) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('Nenhum ciclo de 12 semanas ainda.', style: alnText(15, weight: FontWeight.w700)),
                    const SizedBox(height: 10),
                    FilledButton(
                      onPressed: () => context.push('/alinhamento/ciclos'),
                      child: const Text('Criar o trimestre'),
                    ),
                  ],
                ),
              ),
            );
          }
          return RefreshIndicator(
            color: kAlnPrimary,
            onRefresh: () async => ref.invalidate(planejamentoTrimestralProvider),
            child: ListView(
              padding: const EdgeInsets.only(bottom: 48),
              children: [
                AlnCentro(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _Cabecalho(p: p, onCiclo: (id) => setState(() => _ciclo = id)),
                      const SizedBox(height: 12),
                      _Resumo(p: p),
                      if (p.alertas.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: _vermelho.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              for (final a in p.alertas) Text(a, style: alnText(12.5)),
                              if (p.adiar.isNotEmpty)
                                Text(
                                  'Sugestão: adiar para o próximo trimestre → ${p.adiar.join(', ')}',
                                  style: alnText(12, color: kAlnGold),
                                ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 18),
                      Row(
                        children: [
                          Expanded(
                            child: Text('1 · Projetos por prioridade', style: alnText(15, weight: FontWeight.w800)),
                          ),
                          TextButton.icon(
                            onPressed: () => _adicionar(p),
                            icon: const Icon(Icons.add_rounded, size: 18),
                            label: const Text('Projeto'),
                          ),
                        ],
                      ),
                      Text(
                        'Segure e arraste para ordenar. A ordem decide quem recebe o foco primeiro.',
                        style: alnText(11.5, color: kAlnTextSec),
                      ),
                      const SizedBox(height: 6),
                      ReorderableListView(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        buildDefaultDragHandles: false,
                        onReorderItem: (de, para) {
                          final ids = p.projetos.map((x) => x.id).toList();
                          final id = ids.removeAt(de);
                          ids.insert(para.clamp(0, ids.length), id);
                          _acao('ordenarProjetosTrimestre', {'cicloId': p.cicloId, 'ids': ids});
                        },
                        children: [
                          for (final (i, pr) in p.projetos.indexed)
                            Container(
                              key: ValueKey(pr.id),
                              margin: const EdgeInsets.only(bottom: 6),
                              decoration: _card(
                                borda: (pr.tipo == 'longo' ? _corLongo : _corCurto).withValues(alpha: 0.6),
                              ),
                              child: ListTile(
                                dense: true,
                                leading: ReorderableDragStartListener(
                                  index: i,
                                  child: CircleAvatar(
                                    radius: 14,
                                    backgroundColor: pr.tipo == 'longo' ? _corLongo : _corCurto,
                                    child: Text('${i + 1}', style: alnText(12, weight: FontWeight.w900)),
                                  ),
                                ),
                                title: Text(
                                  '${pr.icone ?? '✅'} ${pr.titulo}',
                                  style: alnText(13.5, weight: FontWeight.w600),
                                ),
                                subtitle: Text(
                                  '${pr.semanasFoco.length} semana(s) de foco'
                                  '${pr.faltamSemanas != null && pr.faltamSemanas! > 0 ? ' · faltam ${pr.faltamSemanas}' : ''}'
                                  '${pr.atrasado ? ' · ⚠️ atrasado' : ''}',
                                  style: alnText(11.5, color: pr.atrasado ? kAlnGold : kAlnTextSec),
                                ),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    ActionChip(
                                      backgroundColor: _corExp.withValues(alpha: 0.2),
                                      side: BorderSide.none,
                                      label: Text(pr.expectativaLabel, style: alnText(12, weight: FontWeight.w700)),
                                      onPressed: () async {
                                        final e = await _pedirExpectativa(
                                          pr.titulo,
                                          min: pr.expectativaMin,
                                          max: pr.expectativaMax,
                                        );
                                        if (e != null) {
                                          await _acao('salvarExpectativa', {
                                            'cicloId': p.cicloId,
                                            'projectId': pr.id,
                                            'min': e.min,
                                            'max': e.max,
                                          });
                                        }
                                      },
                                    ),
                                    IconButton(
                                      tooltip: 'Tirar do trimestre',
                                      icon: const Icon(Icons.close_rounded, size: 18, color: kAlnTextSec),
                                      onPressed: () =>
                                          _acao('removerProjetoTrimestre', {'cicloId': p.cicloId, 'projectId': pr.id}),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                      if (p.projetos.isEmpty)
                        Text(
                          'Adicione os planos de ação deste trimestre, do mais ao menos prioritário.',
                          style: alnText(13, color: kAlnTextSec),
                        ),
                      const SizedBox(height: 18),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '3 · Foco semanal (proteja os blocos)',
                              style: alnText(15, weight: FontWeight.w800),
                            ),
                          ),
                          if (p.projetos.isNotEmpty)
                            TextButton.icon(
                              onPressed: () => _acao('sugerirDistribuicao', {
                                'cicloId': p.cicloId,
                              }, ok: '✨ Foco distribuído pela prioridade (até ${p.maxFocoSemana} por semana).'),
                              icon: const Icon(Icons.auto_awesome_rounded, size: 18),
                              label: const Text('Sugerir'),
                            ),
                        ],
                      ),
                      Text(
                        'Toque nas células para marcar o foco. Semanas passadas mostram o executado: ✅ cumprida · ⚠️ parcial · ❌ sem execução.',
                        style: alnText(11.5, color: kAlnTextSec),
                      ),
                      const SizedBox(height: 8),
                      _Matriz(
                        p: p,
                        onToggle: (pr, s) =>
                            _acao('alternarFocoSemana', {'cicloId': p.cicloId, 'projectId': pr.id, 'semana': s}),
                      ),
                      const SizedBox(height: 18),
                      _Revisao(p: p),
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
}

class _Cabecalho extends StatelessWidget {
  final PlanejamentoTrimestral p;
  final ValueChanged<String> onCiclo;
  const _Cabecalho({required this.p, required this.onCiclo});

  @override
  Widget build(BuildContext context) {
    final c = p.ciclo!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '${c['titulo']} · ${_ddmm('${c['inicio']}')} → ${_ddmm('${c['fim']}')}',
                style: alnText(15, weight: FontWeight.w800),
              ),
            ),
            if (p.ciclos.length > 1)
              PopupMenuButton<String>(
                color: kAlnSurface,
                icon: const Icon(Icons.swap_horiz_rounded, color: Colors.white),
                onSelected: onCiclo,
                itemBuilder: (_) => [
                  for (final x in p.ciclos)
                    PopupMenuItem(
                      value: x.id,
                      child: Text('${x.titulo}${x.status == 'ativo' ? ' · ativo' : ''}', style: alnText(13.5)),
                    ),
                ],
              ),
          ],
        ),
        Text(
          p.semanaAtual == 0 ? 'O trimestre ainda não começou.' : 'Semana ${p.semanaAtual} de 12',
          style: alnText(12.5, color: kAlnTextSec),
        ),
        if (p.metas.isNotEmpty) ...[
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final m in p.metas)
                Chip(
                  backgroundColor: kAlnSurfaceAlt,
                  side: const BorderSide(color: kAlnBorder),
                  label: Text('🎯 ${m['titulo']} · ${m['progresso'] ?? 0}%', style: alnText(11.5)),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _Resumo extends StatelessWidget {
  final PlanejamentoTrimestral p;
  const _Resumo({required this.p});

  @override
  Widget build(BuildContext context) {
    final soma = (p.carga['somaExpectativas'] as num?)?.toInt() ?? 0;
    final cap = (p.carga['capacidade'] as num?)?.toInt() ?? 36;
    final ad = p.aderencia;
    Widget box(String t, String v, String s, Color cor) => Expanded(
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: _card(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(t, style: alnText(11, color: kAlnTextSec)),
            Text(
              v,
              style: alnText(17, weight: FontWeight.w900, color: cor),
            ),
            Text(s, style: alnText(10.5, color: kAlnTextSec)),
          ],
        ),
      ),
    );
    return Row(
      children: [
        box(
          'Projetos',
          '${p.projetos.length}',
          'até ${p.carga['maxProjetos'] ?? 6} no trimestre',
          p.projetos.length > ((p.carga['maxProjetos'] as num?) ?? 6) ? _vermelho : Colors.white,
        ),
        const SizedBox(width: 8),
        box('2 · Carga', '$soma/$cap', 'semanas de foco', soma > cap ? _vermelho : _corExp),
        const SizedBox(width: 8),
        box(
          'Aderência',
          ad['pct'] == null ? '—' : '${ad['pct']}%',
          '${ad['cumpridas'] ?? 0}/${ad['planejadas'] ?? 0} semanas',
          (ad['pct'] as num? ?? 0) >= 80 ? _verde : kAlnGold,
        ),
      ],
    );
  }
}

class _Matriz extends StatelessWidget {
  final PlanejamentoTrimestral p;
  final void Function(ProjetoTrimestre, int) onToggle;
  const _Matriz({required this.p, required this.onToggle});

  Widget _celula(ProjetoTrimestre pr, CelulaFoco c, SemanaTrimestre s) {
    String txt = '';
    Color fundo = kAlnSurface;
    if (c.planejada) {
      fundo = _verde.withValues(alpha: 0.18);
      txt = switch (c.execucao) {
        'feito' => '✅',
        'parcial' => '⚠️',
        'nada' => s.passada ? '❌' : '☑️',
        _ => '☑️',
      };
    } else if (c.execucao == 'feito' || c.execucao == 'parcial') {
      txt = '·';
    }
    return InkWell(
      onTap: () => onToggle(pr, c.semana),
      child: Container(
        width: _colSemana,
        height: 44,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: fundo,
          border: Border.all(color: s.atual ? _azul : kAlnBorder, width: s.atual ? 1.5 : 0.5),
        ),
        child: Text(txt, style: const TextStyle(fontSize: 16)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lotacao = p.focoPorSemana;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _cab('Projetos / Planos', _colProjeto, const Color(0xFF94A3B8)),
              _cab('Expectativa', _colExp, _corExp),
              for (final s in p.semanas)
                Container(
                  width: _colSemana,
                  height: 44,
                  alignment: Alignment.center,
                  color: s.atual ? _azul : _azul.withValues(alpha: 0.7),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('S${s.n}', style: alnText(11.5, weight: FontWeight.w800)),
                      Text(_ddmm(s.inicio), style: alnText(9, color: Colors.white70)),
                    ],
                  ),
                ),
            ],
          ),
          for (final pr in p.projetos)
            Row(
              children: [
                Container(
                  width: _colProjeto,
                  height: 44,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  alignment: Alignment.centerLeft,
                  color: pr.tipo == 'longo' ? _corLongo : _corCurto,
                  child: Text(
                    '${pr.icone ?? ''} ${pr.titulo}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: alnText(12, weight: FontWeight.w700),
                  ),
                ),
                Container(
                  width: _colExp,
                  height: 44,
                  alignment: Alignment.center,
                  color: _corExp.withValues(alpha: 0.85),
                  child: Text(
                    pr.expectativaLabel,
                    style: alnText(12, weight: FontWeight.w800, color: Colors.black87),
                  ),
                ),
                for (final s in p.semanas)
                  _celula(
                    pr,
                    pr.celulas.firstWhere((c) => c.semana == s.n, orElse: () => CelulaFoco(s.n, false, null)),
                    s,
                  ),
              ],
            ),
          Row(
            children: [
              SizedBox(
                width: _colProjeto,
                child: Text('  Projetos em foco', style: alnText(11, color: kAlnTextSec)),
              ),
              const SizedBox(width: _colExp),
              for (var i = 0; i < p.semanas.length; i++)
                SizedBox(
                  width: _colSemana,
                  child: Text(
                    i < lotacao.length ? '${lotacao[i]}' : '',
                    textAlign: TextAlign.center,
                    style: alnText(
                      11.5,
                      weight: FontWeight.w800,
                      color: i < lotacao.length && lotacao[i] > p.maxFocoSemana ? _vermelho : kAlnTextSec,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _cab(String t, double w, Color cor) => Container(
    width: w,
    height: 44,
    padding: const EdgeInsets.symmetric(horizontal: 8),
    alignment: Alignment.centerLeft,
    color: cor.withValues(alpha: 0.5),
    child: Text(t, style: alnText(12, weight: FontWeight.w800)),
  );
}

class _Revisao extends StatelessWidget {
  final PlanejamentoTrimestral p;
  const _Revisao({required this.p});

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(16),
    onTap: () => context.push('/alinhamento/ciclos/${p.cicloId}'),
    child: Container(
      padding: const EdgeInsets.all(14),
      decoration: _card(borda: const Color(0xFFC026D3).withValues(alpha: 0.55)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('↔ Revisão de Ciclos', style: alnText(14.5, weight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text(
            'Aderência ao plano: ${p.aderencia['pct'] ?? '—'}% das semanas de foco já vividas foram cumpridas.',
            style: alnText(12.5),
          ),
          if (p.atrasados.isNotEmpty)
            Text(
              '⚠️ Atrasados em relação à expectativa: ${p.atrasados.join(', ')}',
              style: alnText(12, color: kAlnGold),
            ),
          const SizedBox(height: 4),
          Text('Toque para revisar e reforçar o ciclo.', style: alnText(11.5, color: kAlnTextSec)),
        ],
      ),
    ),
  );
}
