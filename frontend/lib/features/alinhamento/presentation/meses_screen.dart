import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/alinhamento_repository.dart';
import '../data/meses.dart';
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'metas_planner_screen.dart' show secaoMetasCiclo;
import 'widgets/mes_estrategico_painel.dart';

// Meses 📅 e Revisão Trimestral 🎯 — bancos de revisão com conexões (semanas, ano, gratidão, finanças),
// efetividade/performance, pilares e KPIs de YouTube, Produtos e Instagram.

const _verde = Color(0xFF10B981);
const _corMes = Color(0xFF60A5FA);
const _corYt = Color(0xFFEF4444);
const _corProd = Color(0xFFF59E0B);
const _corIg = Color(0xFFD946EF);

BoxDecoration _card({Color? borda}) => BoxDecoration(
  color: kAlnSurface,
  borderRadius: BorderRadius.circular(16),
  border: Border.all(color: borda ?? kAlnBorder),
);

String _ddmm(String? iso) => iso == null || iso.length < 10 ? '' : '${iso.substring(8, 10)}/${iso.substring(5, 7)}';

String _v(dynamic x, {String suf = ''}) {
  if (x == null) return '—';
  final n = x as num;
  return '${n % 1 == 0 ? n.toInt() : n.toStringAsFixed(1)}$suf';
}

String _brl(dynamic x) {
  if (x == null) return '—';
  final n = (x as num).toDouble();
  final neg = n < 0;
  final s = n.abs().toStringAsFixed(2).replaceAll('.', ',');
  final partes = s.split(',');
  final inteiro = partes[0].replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (m) => '.');
  return '${neg ? '-' : ''}R\$ $inteiro,${partes[1]}';
}

Widget _kpiBox(String t, String v, {String? sub, Color? cor, double? largura}) => SizedBox(
  width: largura,
  child: Container(
    padding: const EdgeInsets.all(10),
    decoration: _card(),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(t, style: alnText(11, color: kAlnTextSec)),
        Text(
          v,
          style: alnText(15, weight: FontWeight.w900, color: cor ?? Colors.white),
        ),
        if (sub != null && sub.isNotEmpty) Text(sub, style: alnText(10.5, color: kAlnTextSec)),
      ],
    ),
  ),
);

Widget _grade(List<Widget> filhos) => LayoutBuilder(
  builder: (context, c) {
    final col = c.maxWidth >= 620 ? 4 : 2;
    final w = (c.maxWidth - (col - 1) * 8) / col;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [for (final f in filhos) SizedBox(width: w, child: f)],
    );
  },
);

/// Diálogo genérico para editar números (KPIs ou metas).
Future<Map<String, dynamic>?> editarNumeros(
  BuildContext context,
  String titulo,
  List<(String, String, bool)> campos,
  Map<String, dynamic> atuais,
) async {
  final ctrls = {
    for (final (k, _, _) in campos) k: TextEditingController(text: atuais[k] == null ? '' : _v(atuais[k])),
  };
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: kAlnSurface,
      title: Text(titulo, style: alnText(17, weight: FontWeight.w700)),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final (k, l, dec) in campos)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: TextField(
                    controller: ctrls[k],
                    keyboardType: TextInputType.numberWithOptions(decimal: dec, signed: true),
                    style: alnText(14),
                    decoration: alnInputDecoration(label: l),
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Salvar')),
      ],
    ),
  );
  if (ok != true) return null;
  return {for (final e in ctrls.entries) e.key: e.value.text.trim()};
}

// ── Lista de meses ──

class MesesScreen extends ConsumerStatefulWidget {
  const MesesScreen({super.key});

  @override
  ConsumerState<MesesScreen> createState() => _MesesScreenState();
}

class _MesesScreenState extends ConsumerState<MesesScreen> {
  int _ano = DateTime.now().year;

  @override
  Widget build(BuildContext context) => AlnScaffold(
    backgroundColor: kAlnBackground,
    bottomNavigationBar: const AlnBottomNav(index: AlnBottomNav.revisao),
    appBar: AppBar(
      backgroundColor: Colors.transparent,
      elevation: 0,
      iconTheme: const IconThemeData(color: Colors.white),
      title: Text('📅 Meses', style: alnText(19, weight: FontWeight.w800)),
      actions: [
        IconButton(
          onPressed: () => setState(() => _ano--),
          icon: const Icon(Icons.chevron_left_rounded, color: Colors.white),
        ),
        Center(
          child: Text('$_ano', style: alnText(15, weight: FontWeight.w800)),
        ),
        IconButton(
          onPressed: () => setState(() => _ano++),
          icon: const Icon(Icons.chevron_right_rounded, color: Colors.white),
        ),
      ],
    ),
    body: ref
        .watch(mesesProvider(_ano))
        .when(
          loading: () => const Center(child: CircularProgressIndicator(color: kAlnPrimary)),
          error: (e, _) => Center(
            child: Text(e.toString(), style: alnText(13, color: kAlnTextSec)),
          ),
          data: (meses) => ListView(
            padding: const EdgeInsets.only(bottom: 48),
            children: [
              AlnCentro(
                child: Column(
                  children: [
                    if (meses.isEmpty) Text('Nenhum mês neste ano ainda.', style: alnText(13, color: kAlnTextSec)),
                    for (final m in meses)
                      InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () => context.push('/alinhamento/resultados/mes?mes=${m.mes}'),
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(14),
                          decoration: _card(borda: m.atual ? _corMes : null),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(m.titulo, style: alnText(15, weight: FontWeight.w800)),
                                  ),
                                  if (m.revisado) const Text('✅'),
                                ],
                              ),
                              if (m.s('foco') != null) Text('🎯 ${m.s('foco')}', style: alnText(13)),
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 10,
                                runSpacing: 4,
                                children: [
                                  Text('Efetividade ${_v(m.n('efetividadeMensal'), suf: '%')}', style: alnText(12)),
                                  Text('Perf. semanal ${_v(m.n('performanceSemanal'), suf: '%')}', style: alnText(12)),
                                  Text('🏛 ${m.s('statusPilares') ?? ''}', style: alnText(12)),
                                  Text('💰 ${_brl(m.n('balanco'))}', style: alnText(12)),
                                  Text('▶️ ${m.status['youtube'] ?? ''}', style: alnText(12)),
                                  Text('🛍 ${m.status['produtos'] ?? ''}', style: alnText(12)),
                                  Text('📸 ${m.status['instagram'] ?? ''}', style: alnText(12)),
                                ],
                              ),
                            ],
                          ),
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

// ── Detalhe do mês ──

class MesScreen extends ConsumerWidget {
  final String mes;
  const MesScreen({super.key, this.mes = ''});

  @override
  Widget build(BuildContext context, WidgetRef ref) => AlnScaffold(
    backgroundColor: kAlnBackground,
    bottomNavigationBar: const AlnBottomNav(index: AlnBottomNav.revisao),
    appBar: AppBar(
      backgroundColor: Colors.transparent,
      elevation: 0,
      iconTheme: const IconThemeData(color: Colors.white),
      title: Text('📅 Mês', style: alnText(18, weight: FontWeight.w800)),
      actions: [
        IconButton(
          tooltip: 'Todos os meses',
          icon: const Icon(Icons.view_list_rounded, color: Colors.white),
          onPressed: () => context.push('/alinhamento/meses'),
        ),
      ],
    ),
    body: ref
        .watch(mesProvider(mes))
        .when(
          loading: () => const Center(child: CircularProgressIndicator(color: kAlnPrimary)),
          error: (e, _) => Center(
            child: Text(e.toString(), style: alnText(13, color: kAlnTextSec)),
          ),
          data: (m) => _MesDetalhe(key: ValueKey(m.mes), m: m),
        ),
  );
}

class _MesDetalhe extends ConsumerStatefulWidget {
  final MesRegistro m;
  const _MesDetalhe({super.key, required this.m});

  @override
  ConsumerState<_MesDetalhe> createState() => _MesDetalheState();
}

class _MesDetalheState extends ConsumerState<_MesDetalhe> {
  MesRegistro get m => widget.m;
  late final _foco = TextEditingController(text: m.s('foco'));
  late final _analise = TextEditingController(text: m.s('analisePerformance'));
  late final _resumo = TextEditingController(text: m.s('resumo'));
  late final List<TextEditingController> _licoes = _ctrls(m.strs('licoes'));
  late final List<TextEditingController> _aprender = _ctrls(m.strs('aprender'));
  late final Map<String, List<TextEditingController>> _conteudo = {
    for (final (c, _) in kCanaisConteudo) c: _ctrls(m.conteudo(c)),
  };
  bool _salvando = false;

  static List<TextEditingController> _ctrls(List<String> xs) => [
    for (var i = 0; i < (xs.length < 3 ? 3 : xs.length); i++) TextEditingController(text: i < xs.length ? xs[i] : ''),
  ];

  @override
  void dispose() {
    for (final c in [_foco, _analise, _resumo, ..._licoes, ..._aprender, ..._conteudo.values.expand((x) => x)]) {
      c.dispose();
    }
    super.dispose();
  }

  void _recarregar() {
    ref.invalidate(mesProvider);
    ref.invalidate(mesesProvider);
    ref.invalidate(ciclosResultadosProvider);
    ref.invalidate(trimestreRevisaoProvider);
  }

  Future<void> _mut(String nome, Map<String, dynamic> dados, {String? ok}) async {
    try {
      await ref.read(alinhamentoRepositoryProvider).acaoDia(nome, {'mes': m.mes, ...dados});
      _recarregar();
      if (ok != null && mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ok)));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  Future<void> _salvarTudo() async {
    setState(() => _salvando = true);
    List<String> t(List<TextEditingController> l) => l.map((c) => c.text.trim()).where((x) => x.isNotEmpty).toList();
    await _mut('salvarMes', {
      'foco': _foco.text,
      'analisePerformance': _analise.text,
      'resumo': _resumo.text,
      'licoes': t(_licoes),
      'aprender': t(_aprender),
      'conteudo': {for (final e in _conteudo.entries) e.key: t(e.value)},
    }, ok: '💾 Mês salvo');
    if (mounted) setState(() => _salvando = false);
  }

  Future<void> _editarKpis(String titulo, List<(String, String, bool)> campos) async {
    final r = await editarNumeros(context, titulo, campos, m.kpis);
    if (r != null) await _mut('salvarKpisMes', r, ok: '📊 KPIs salvos');
  }

  Future<void> _encerrar() async {
    final funcionou = TextEditingController(text: m.s('funcionou'));
    final nao = TextEditingController(text: m.s('naoFuncionou'));
    final ajuste = TextEditingController(text: m.s('ajuste'));
    final foco = TextEditingController(text: m.s('focoProximo'));
    var nota = (m.n('nota') ?? 4).toInt();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          backgroundColor: kAlnSurface,
          title: Text('6. Encerrar a revisão e criar o novo mês 🗓', style: alnText(16, weight: FontWeight.w700)),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final (c, l) in [
                    (funcionou, '✅ O que funcionou?'),
                    (nao, '❌ O que não funcionou?'),
                    (ajuste, '🔧 Ajuste no processo (vira refinamento)'),
                    (foco, '🎯 Foco do próximo mês'),
                  ])
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: TextField(
                        controller: c,
                        maxLines: 2,
                        style: alnText(14),
                        decoration: alnInputDecoration(label: l),
                      ),
                    ),
                  Row(
                    children: [
                      Expanded(child: Text('⭐ Nota do mês', style: alnText(13.5))),
                      for (var i = 1; i <= 5; i++)
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          onPressed: () => setD(() => nota = i),
                          icon: Icon(i <= nota ? Icons.star_rounded : Icons.star_border_rounded, color: kAlnGold),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Encerrar e criar o novo mês')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    await _salvarTudo();
    await _mut('salvarRevisaoMes', {
      'funcionou': funcionou.text.trim(),
      'naoFuncionou': nao.text.trim(),
      'ajuste': ajuste.text.trim(),
      'focoProximo': foco.text.trim(),
      'nota': nota,
    });
    if (mounted && m.proximo != null) context.pushReplacement('/alinhamento/resultados/mes?mes=${m.proximo}');
  }

  Widget _secao(String titulo, List<Widget> filhos, {Color? cor, Widget? acao}) => Container(
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(14),
    decoration: _card(borda: cor?.withValues(alpha: 0.5)),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(titulo, style: alnText(15, weight: FontWeight.w800)),
            ),
            ?acao,
          ],
        ),
        const SizedBox(height: 8),
        ...filhos,
      ],
    ),
  );

  Widget _item(Map<String, dynamic> it) {
    final chave = it['chave'] as String;
    final feito = m.checklist.contains(chave);
    return Row(
      children: [
        Checkbox(
          value: feito,
          activeColor: _verde,
          onChanged: (v) => _mut('marcarChecklistMes', {'chave': chave, 'feito': v == true}),
        ),
        Expanded(
          child: Text(
            '${it['texto']}',
            style: alnText(
              13,
              color: feito ? kAlnTextSec : Colors.white,
            ).copyWith(decoration: feito ? TextDecoration.lineThrough : null),
          ),
        ),
        if (it['rota'] != null)
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.open_in_new_rounded, size: 16, color: kAlnTextSec),
            onPressed: () => context.push('${it['rota']}'),
          ),
      ],
    );
  }

  Widget _lista(String titulo, List<TextEditingController> ctrls) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.only(top: 6, bottom: 4),
        child: Text(
          titulo,
          style: alnText(13, weight: FontWeight.w700, color: _corMes),
        ),
      ),
      for (final c in ctrls)
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: TextField(
            controller: c,
            style: alnText(13.5),
            decoration: alnInputDecoration(hint: '•'),
          ),
        ),
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          onPressed: () => setState(() => ctrls.add(TextEditingController())),
          icon: const Icon(Icons.add_rounded, size: 16),
          label: const Text('item'),
        ),
      ),
    ],
  );

  Widget _canal(String titulo, Color cor, List<(String, String, bool)> campos, List<Widget> destaques, String status) =>
      _secao(
        titulo,
        [_grade(destaques), const SizedBox(height: 8), Text(status, style: alnText(12.5, weight: FontWeight.w700))],
        cor: cor,
        acao: IconButton(
          icon: const Icon(Icons.edit_rounded, color: Colors.white, size: 18),
          onPressed: () => _editarKpis(titulo, campos),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final k = m.kpis;
    final fin = m.financas;
    final prog = m.m('progressoChecklist');
    final secoes = m.l('estrutura');
    return ListView(
      padding: const EdgeInsets.only(bottom: 48),
      children: [
        AlnCentro(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  IconButton(
                    onPressed: m.anterior == null
                        ? null
                        : () => context.pushReplacement('/alinhamento/resultados/mes?mes=${m.anterior}'),
                    icon: const Icon(Icons.chevron_left_rounded, color: Colors.white),
                  ),
                  Expanded(
                    child: Column(
                      children: [
                        Text(m.titulo, style: alnText(18, weight: FontWeight.w800)),
                        Text(
                          'Data ${_ddmm(m.mes)} · Deadline ${_ddmm(m.deadline)}'
                          '${m.n('diasRestantes') != null ? ' · faltam ${m.n('diasRestantes')} dias' : ''}'
                          '${m.revisado ? ' · ✅ revisado' : ''}',
                          style: alnText(12, color: kAlnTextSec),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: m.proximo == null
                        ? null
                        : () => context.pushReplacement('/alinhamento/resultados/mes?mes=${m.proximo}'),
                    icon: const Icon(Icons.chevron_right_rounded, color: Colors.white),
                  ),
                ],
              ),
              Wrap(
                spacing: 6,
                children: [
                  ActionChip(
                    label: Text('🧭 Ano ${m.ano}', style: alnText(12)),
                    onPressed: () => context.push('/alinhamento/anos/${m.ano}'),
                  ),
                  ActionChip(
                    label: Text('✨ ${m.n('gratidaoTotal') ?? 0} gratidões', style: alnText(12)),
                    onPressed: () => context.push('/alinhamento/gratidao'),
                  ),
                  ActionChip(
                    label: Text('💰 Finanças', style: alnText(12)),
                    onPressed: () => context.push('/alinhamento/planner-financeiro'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _secao('🎯 Foco, análise & resumo', [
                for (final (c, l, n) in [
                  (_foco, '🎯 Foco do mês', 2),
                  (_analise, '📊 Análise de performance mensal', 4),
                  (_resumo, '📝 Resumo', 4),
                ])
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: TextField(
                      controller: c,
                      minLines: 1,
                      maxLines: n,
                      style: alnText(14),
                      decoration: alnInputDecoration(label: l),
                    ),
                  ),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton(
                    onPressed: _salvando ? null : _salvarTudo,
                    child: Text(_salvando ? 'Salvando…' : 'Salvar'),
                  ),
                ),
              ], cor: kAlnPrimary),
              secaoMetasCiclo(
                '🎯 Metas do mês',
                m.l('metas'),
                onPlanner: () => context.push('/alinhamento/metas-planner'),
                destaque: const ['consistencia', 'resultado'],
              ),
              MesEstrategicoPainel(
                m: m,
                onSelectSemana: (inicio) => context.push('/alinhamento/semanas/$inicio'),
              ),
              _secao('🗓 Semanas (conexão)', [
                for (final s in m.l('semanas'))
                  InkWell(
                    onTap: () => context.push('/alinhamento/semanas/${s['inicio']}'),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text('${s['titulo']}', style: alnText(13, weight: FontWeight.w600)),
                          ),
                          Text(
                            'ef ${_v(s['efetividade'], suf: '%')} · perf ${_v(s['performance'], suf: '%')} · ✨${s['gratidao'] ?? 0}',
                            style: alnText(11.5, color: kAlnTextSec),
                          ),
                        ],
                      ),
                    ),
                  ),
                if (m.l('semanas').isEmpty)
                  Text('Sem semanas vividas neste mês ainda.', style: alnText(12.5, color: kAlnTextSec)),
                const SizedBox(height: 6),
                Text(
                  m.l('pilaresLista').isEmpty
                      ? 'Pilares: avalie cada pilar nas semanas.'
                      : 'Pilares: ${m.l('pilaresLista').map((p) => '${p['emoji'] ?? ''} ${p['nome']} ${_v(p['media'])}').join(' · ')}',
                  style: alnText(12, color: kAlnTextSec),
                ),
              ]),
              _secao(
                '💰 Finanças (conexão)',
                [
                  _grade([
                    _kpiBox(
                      'Receitas',
                      _brl(k['receitas']),
                      sub: k['receitas'] == null && fin?['rendaMensal'] != null
                          ? 'renda: ${_brl(fin!['rendaMensal'])}'
                          : null,
                    ),
                    _kpiBox(
                      'Despesas',
                      _brl(k['despesas']),
                      sub: k['despesas'] == null && fin?['compromissoMensal'] != null
                          ? 'compromisso: ${_brl(fin!['compromissoMensal'])}'
                          : null,
                    ),
                    _kpiBox('Balanço', _brl(m.n('balanco'))),
                    _kpiBox('Saúde financeira', _v(fin?['score'], suf: '/100')),
                  ]),
                  for (final a in ((fin?['alertas'] as List?) ?? const []))
                    Text('$a', style: alnText(12, color: kAlnGold)),
                ],
                cor: _verde,
                acao: IconButton(
                  icon: const Icon(Icons.edit_rounded, color: Colors.white, size: 18),
                  onPressed: () => _editarKpis('💰 Receitas e despesas do mês', kKpisFinancas),
                ),
              ),
              _canal('▶️ YouTube (KPIs)', _corYt, kKpisYoutube, [
                _kpiBox('Inscritos ganhos', _v(k['ytInscritos'])),
                _kpiBox('Views', _v(k['ytViews'])),
                _kpiBox('Receita', _brl(k['ytReceita'])),
                _kpiBox('Vídeos', _v(k['ytVideos'])),
              ], '${m.status['youtube'] ?? ''}'),
              _canal('🛍 Produtos (KPIs)', _corProd, kKpisProdutos, [
                _kpiBox('Total de vendas', _v(k['prodVendas'])),
                _kpiBox('Faturamento', _brl(k['prodFaturamento'])),
                _kpiBox('Lucro total', _brl(k['prodLucro'])),
              ], '${m.status['produtos'] ?? ''}'),
              _canal('📸 Instagram (KPIs)', _corIg, kKpisInstagram, [
                _kpiBox('Seguidores ganhos', _v(k['igSeguidores'])),
                _kpiBox('Visitas ao perfil', _v(k['igVisitas'])),
                _kpiBox('Engajamento', _v(k['igEngajamento'], suf: '%')),
                _kpiBox('Toques no site', _v(k['igToquesSite'])),
                _kpiBox('Posts', _v(k['igPosts'])),
              ], '${m.status['instagram'] ?? ''}'),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: () async {
                    final r = await editarNumeros(context, '🎯 Metas mensais dos KPIs', kKpiMetas, m.m('metasKpi'));
                    if (r != null) {
                      await _mut('salvarKpiMetas', r, ok: '🎯 Metas salvas: os status passam a comparar com elas.');
                    }
                  },
                  icon: const Icon(Icons.flag_rounded, size: 18),
                  label: const Text('Metas dos KPIs'),
                ),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: Text('🧭 Estrutura da revisão mensal', style: alnText(16, weight: FontWeight.w800)),
                  ),
                  Text(
                    '${prog['feitos'] ?? 0}/${prog['total'] ?? 0}',
                    style: alnText(14, weight: FontWeight.w900, color: _corMes),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              for (final sec in secoes)
                _secao('${sec['n']}. ${sec['titulo']} ${sec['emoji']}', [
                  for (final it in ((sec['itens'] as List?) ?? const [])) _item(Map<String, dynamic>.from(it as Map)),
                  if (sec['chave'] == 'pilares' && m.l('vitorias').isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      '🏆 Vitórias do mês',
                      style: alnText(13, weight: FontWeight.w700, color: kAlnGold),
                    ),
                    for (final v in m.l('vitorias').take(8))
                      Text('• ${_ddmm(v['dia'] as String?)} ${v['texto']}', style: alnText(12.5)),
                  ],
                  if (sec['chave'] == 'conhecimento') ...[
                    _lista('⇒ Melhores lições do mês 🧠', _licoes),
                    _lista('⇒ O que eu preciso aprender? 🧠', _aprender),
                  ],
                  if (sec['chave'] == 'editorial') ...[
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        '⇒ Qual será meu foco de conteúdo este mês? 🎦',
                        style: alnText(13, weight: FontWeight.w700),
                      ),
                    ),
                    for (final (c, l) in kCanaisConteudo) _lista(l, _conteudo[c]!),
                  ],
                  if (sec['chave'] == 'conhecimento' || sec['chave'] == 'editorial')
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(onPressed: _salvarTudo, child: const Text('Salvar listas')),
                    ),
                ]),
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: _corMes, minimumSize: const Size.fromHeight(50)),
                onPressed: _encerrar,
                icon: const Icon(Icons.event_available_rounded),
                label: const Text('6. Criar um novo mês e encerrar a revisão 🗓'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ── Revisão Trimestral 🎯 ──

class TrimestreRevisaoScreen extends ConsumerStatefulWidget {
  final String cicloId;
  const TrimestreRevisaoScreen({super.key, this.cicloId = ''});

  @override
  ConsumerState<TrimestreRevisaoScreen> createState() => _TrimestreRevisaoScreenState();
}

class _TrimestreRevisaoScreenState extends ConsumerState<TrimestreRevisaoScreen> {
  late String _ciclo = widget.cicloId;

  @override
  Widget build(BuildContext context) => AlnScaffold(
    backgroundColor: kAlnBackground,
    bottomNavigationBar: const AlnBottomNav(index: AlnBottomNav.revisao),
    appBar: AppBar(
      backgroundColor: Colors.transparent,
      elevation: 0,
      iconTheme: const IconThemeData(color: Colors.white),
      title: Text('🎯 Revisão Trimestral', style: alnText(18, weight: FontWeight.w800)),
      actions: [
        IconButton(
          tooltip: 'Histórico de trimestres',
          icon: const Icon(Icons.insights_rounded, color: Colors.white),
          onPressed: () => context.push('/alinhamento/trimestres'),
        ),
        IconButton(
          tooltip: 'Planejamento trimestral',
          icon: const Icon(Icons.calendar_view_week_rounded, color: Colors.white),
          onPressed: () => context.push('/alinhamento/trimestre'),
        ),
      ],
    ),
    body: ref
        .watch(trimestreRevisaoProvider(_ciclo))
        .when(
          loading: () => const Center(child: CircularProgressIndicator(color: kAlnPrimary)),
          error: (e, _) => Center(
            child: Text(e.toString(), style: alnText(13, color: kAlnTextSec)),
          ),
          data: (t) => t.ciclo == null
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      FilledButton(
                        onPressed: () => context.push('/alinhamento/ciclos'),
                        child: const Text('Criar um ciclo de 12 semanas'),
                      ),
                      TextButton(
                        onPressed: () => context.push('/alinhamento/trimestres'),
                        child: const Text('Ver histórico de trimestres'),
                      ),
                    ],
                  ),
                )
              : _TrimestreDetalhe(key: ValueKey(t.cicloId), t: t, onCiclo: (id) => setState(() => _ciclo = id)),
        ),
  );
}

class _TrimestreDetalhe extends ConsumerStatefulWidget {
  final TrimestreRevisao t;
  final ValueChanged<String> onCiclo;
  const _TrimestreDetalhe({super.key, required this.t, required this.onCiclo});

  @override
  ConsumerState<_TrimestreDetalhe> createState() => _TrimestreDetalheState();
}

class _TrimestreDetalheState extends ConsumerState<_TrimestreDetalhe> {
  TrimestreRevisao get t => widget.t;
  late final _foco = TextEditingController(text: t.s('foco'));
  late final _analise = TextEditingController(text: t.s('analisePerformance'));
  late double _nota = (t.n('nota') ?? 7).toDouble().clamp(1, 10);

  @override
  void dispose() {
    _foco.dispose();
    _analise.dispose();
    super.dispose();
  }

  Future<void> _salvar() async {
    try {
      await ref.read(alinhamentoRepositoryProvider).acaoDia('salvarTrimestreRevisao', {
        'cicloId': t.cicloId,
        'foco': _foco.text,
        'analisePerformance': _analise.text,
        'nota': _nota.round(),
      });
      ref.invalidate(trimestreRevisaoProvider);
      ref.invalidate(ciclosResultadosProvider);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('🎯 Trimestre salvo')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  Widget _bloco(String titulo, Color cor, List<Widget> boxes, {String? status}) => Container(
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(14),
    decoration: _card(borda: cor.withValues(alpha: 0.5)),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(titulo, style: alnText(15, weight: FontWeight.w800)),
        const SizedBox(height: 8),
        _grade(boxes),
        if (status != null) ...[const SizedBox(height: 8), Text(status, style: alnText(12.5, weight: FontWeight.w700))],
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final per = t.m('periodo');
    final ef = t.m('efetividadeDetalhe');
    final prod = t.m('produtos');
    final yt = t.m('youtube');
    final ig = t.m('instagram');
    final fin = t.m('financas');
    return ListView(
      padding: const EdgeInsets.only(bottom: 48),
      children: [
        AlnCentro(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text('${t.ciclo!['titulo']}', style: alnText(17, weight: FontWeight.w800)),
                  ),
                  if (t.ciclos.length > 1)
                    PopupMenuButton<String>(
                      color: kAlnSurface,
                      icon: const Icon(Icons.swap_horiz_rounded, color: Colors.white),
                      onSelected: widget.onCiclo,
                      itemBuilder: (_) => [
                        for (final c in t.ciclos)
                          PopupMenuItem(
                            value: c.id,
                            child: Text(c.titulo, style: alnText(13.5)),
                          ),
                      ],
                    ),
                ],
              ),
              Text(
                'Período ${_ddmm(per['inicio'] as String?)} → ${_ddmm(per['fim'] as String?)} · Ano ${t.n('ano')} · Deadline ${_ddmm(t.s('deadline'))}'
                '${t.n('diasRestantes') != null ? ' · faltam ${t.n('diasRestantes')} dias' : ''}',
                style: alnText(12, color: kAlnTextSec),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: _card(borda: kAlnPrimary.withValues(alpha: 0.5)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      controller: _foco,
                      maxLines: 2,
                      style: alnText(14),
                      decoration: alnInputDecoration(label: '🎯 Foco trimestral'),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _analise,
                      maxLines: 4,
                      style: alnText(14),
                      decoration: alnInputDecoration(label: '📊 Análise de performance'),
                    ),
                    const SizedBox(height: 6),
                    Text('Nota do trimestre: ${_nota.round()}/10', style: alnText(13)),
                    Slider(
                      value: _nota,
                      min: 1,
                      max: 10,
                      divisions: 9,
                      activeColor: kAlnPrimary,
                      onChanged: (v) => setState(() => _nota = v),
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: FilledButton(onPressed: _salvar, child: const Text('Salvar')),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              secaoMetasCiclo(
                '🎯 Metas do trimestre',
                ((t.j['metas'] as List?) ?? const []).map((e) => Map<String, dynamic>.from(e as Map)).toList(),
                onPlanner: () => context.push('/alinhamento/metas-planner'),
                destaque: const ['resultado'],
              ),
              _bloco('✅ Efetividade', kAlnPrimary, [
                _kpiBox('Efetividade', _v(t.n('efetividade'), suf: '%')),
                _kpiBox('Aderência ao plano', _v(ef['aderencia'], suf: '%')),
                _kpiBox('Execução', _v(ef['execucao'], suf: '%')),
                _kpiBox('Tarefas centrais', _v(ef['centrais'], suf: '%')),
              ]),
              _bloco('💰 Finanças (conexão)', _verde, [
                _kpiBox(
                  'Balanço / Lucro trimestral',
                  _brl(t.n('balanco')),
                  cor: ((t.n('balanco') ?? 0) >= 0) ? _verde : const Color(0xFFF87171),
                ),
                _kpiBox('Receitas', _brl(t.n('receitas'))),
                _kpiBox('Despesas', _brl(t.n('despesas'))),
                _kpiBox('Saúde financeira', _v(fin['score'], suf: '/100')),
              ]),
              _bloco('🛍 Produtos (KPIs)', _corProd, [
                _kpiBox('Total de vendas', _v(prod['vendas'])),
                _kpiBox('Faturamento', _brl(prod['faturamento'])),
                _kpiBox('Lucro do trimestre', _brl(prod['lucro'])),
              ], status: 'Status do produto: ${prod['status'] ?? ''}'),
              _bloco('▶️ YouTube (KPIs)', _corYt, [
                _kpiBox('Ganho de audiência', _v(yt['audiencia']), sub: 'inscritos'),
                _kpiBox('Views', _v(yt['views'])),
                _kpiBox('Receitas YT', _brl(yt['receitas'])),
                _kpiBox('Vídeos', _v(yt['videos'])),
              ], status: 'Status YouTube: ${yt['status'] ?? ''}'),
              _bloco('📸 Instagram (KPIs)', _corIg, [
                _kpiBox('Crescimento IG', _v(ig['crescimento']), sub: 'seguidores'),
                _kpiBox('Visitas ao perfil', _v(ig['visitas'])),
                _kpiBox('Média de visitas', _v(ig['mediaVisitas']), sub: 'por mês'),
                _kpiBox('Engajamento', _v(ig['engajamento'], suf: '%')),
                _kpiBox('Toques no site', _v(ig['toquesSite'])),
              ], status: 'Status IG: ${ig['status'] ?? ''}'),
              Text(
                '📅 Meses do trimestre (os KPIs são lançados em cada mês)',
                style: alnText(14, weight: FontWeight.w800),
              ),
              const SizedBox(height: 6),
              for (final mm in t.meses)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  onTap: () => context.push('/alinhamento/resultados/mes?mes=${mm['mes']}'),
                  title: Text('${mm['titulo']}', style: alnText(13.5)),
                  trailing: Text(
                    mm['kpis'] == null ? 'sem KPIs' : 'KPIs ✓',
                    style: alnText(12, color: mm['kpis'] == null ? kAlnGold : _verde),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
