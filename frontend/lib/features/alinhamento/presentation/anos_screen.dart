import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/alinhamento_repository.dart';
import '../data/meses.dart';
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'metas_planner_screen.dart' show secaoMetasCiclo;

// Anos 🧭 — banco de revisão anual: Review (expectativas · performance · gratidão) e KPIs do ano
// (livros, corridas, hábitos, relatório financeiro, produtos, YouTube e Instagram).

const _verde = Color(0xFF10B981);
const _vermelho = Color(0xFFF87171);
const _corAno = Color(0xFFFBBF24);
const _corYt = Color(0xFFEF4444);
const _corProd = Color(0xFFF59E0B);
const _corIg = Color(0xFFD946EF);

BoxDecoration _card({Color? borda}) => BoxDecoration(
  color: kAlnSurface,
  borderRadius: BorderRadius.circular(16),
  border: Border.all(color: borda ?? kAlnBorder),
);

String _ddmm(String? iso) =>
    iso == null || iso.length < 10 ? '' : '${iso.substring(8, 10)}/${iso.substring(5, 7)}/${iso.substring(0, 4)}';

String _v(dynamic x, {String suf = ''}) {
  if (x == null) return '—';
  final n = x as num;
  return '${n % 1 == 0 ? n.toInt() : n.toStringAsFixed(1)}$suf';
}

String _brl(dynamic x) {
  if (x == null) return '—';
  final n = (x as num).toDouble();
  final s = n.abs().toStringAsFixed(2).replaceAll('.', ',');
  final p = s.split(',');
  final inteiro = p[0].replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (m) => '.');
  return '${n < 0 ? '-' : ''}R\$ $inteiro,${p[1]}';
}

Widget _box(String t, String v, {String? sub, Color? cor}) => Container(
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

Widget _divisor(String titulo) => Padding(
  padding: const EdgeInsets.only(top: 18, bottom: 10),
  child: Row(
    children: [
      Text(
        titulo,
        style: alnText(16, weight: FontWeight.w900, color: _corAno),
      ),
      const SizedBox(width: 10),
      Expanded(child: Container(height: 1, color: _corAno.withValues(alpha: 0.4))),
    ],
  ),
);

// ── Lista ──

class AnosScreen extends ConsumerWidget {
  const AnosScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    backgroundColor: kAlnBackground,
    appBar: AppBar(
      backgroundColor: Colors.transparent,
      elevation: 0,
      iconTheme: const IconThemeData(color: Colors.white),
      title: Text('🧭 Anos', style: alnText(19, weight: FontWeight.w800)),
    ),
    body: ref
        .watch(anosProvider)
        .when(
          loading: () => const Center(child: CircularProgressIndicator(color: kAlnPrimary)),
          error: (e, _) => Center(
            child: Text(e.toString(), style: alnText(13, color: kAlnTextSec)),
          ),
          data: (anos) => ListView(
            padding: const EdgeInsets.only(bottom: 48),
            children: [
              AlnCentro(
                child: Column(
                  children: [
                    for (final a in anos)
                      InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () => context.push('/alinhamento/anos/${a.ano}'),
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(14),
                          decoration: _card(borda: a.atual ? _corAno : null),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text('${a.ano}', style: alnText(20, weight: FontWeight.w900)),
                                  ),
                                  if (a.revisado) const Text('✅'),
                                ],
                              ),
                              if (a.atual) ...[
                                const SizedBox(height: 4),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(4),
                                  child: LinearProgressIndicator(
                                    value: (a.n('progressoAno') ?? 0) / 100,
                                    minHeight: 6,
                                    color: _corAno,
                                    backgroundColor: kAlnSurfaceAlt,
                                  ),
                                ),
                                Text(
                                  '${a.n('progressoAno')}% do ano · faltam ${a.n('diasRestantes')} dias',
                                  style: alnText(11.5, color: kAlnTextSec),
                                ),
                              ],
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 10,
                                runSpacing: 4,
                                children: [
                                  Text('🏆 ${a.s('statusPerformance') ?? ''}', style: alnText(12)),
                                  Text('📚 ${a.m('livros')['lidos'] ?? 0} lidos', style: alnText(12)),
                                  Text('🏃 ${_v(a.m('corridas')['km'])} km', style: alnText(12)),
                                  Text('💪 ${a.s('statusHabitos') ?? ''}', style: alnText(12)),
                                  Text('💰 ${_brl(a.m('financas')['saldoAnual'])}', style: alnText(12)),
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

// ── Detalhe ──

class AnoScreen extends ConsumerWidget {
  final int ano;
  const AnoScreen({super.key, required this.ano});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    backgroundColor: kAlnBackground,
    appBar: AppBar(
      backgroundColor: Colors.transparent,
      elevation: 0,
      iconTheme: const IconThemeData(color: Colors.white),
      title: Text('🧭 Ano $ano', style: alnText(18, weight: FontWeight.w800)),
      actions: [
        IconButton(
          tooltip: 'Todos os anos',
          icon: const Icon(Icons.view_list_rounded, color: Colors.white),
          onPressed: () => context.push('/alinhamento/anos'),
        ),
      ],
    ),
    body: ref
        .watch(anoProvider(ano))
        .when(
          loading: () => const Center(child: CircularProgressIndicator(color: kAlnPrimary)),
          error: (e, _) => Center(
            child: Text(e.toString(), style: alnText(13, color: kAlnTextSec)),
          ),
          data: (a) => _AnoDetalhe(key: ValueKey(a.ano), a: a),
        ),
  );
}

class _AnoDetalhe extends ConsumerStatefulWidget {
  final AnoRegistro a;
  const _AnoDetalhe({super.key, required this.a});

  @override
  ConsumerState<_AnoDetalhe> createState() => _AnoDetalheState();
}

class _AnoDetalheState extends ConsumerState<_AnoDetalhe> {
  AnoRegistro get a => widget.a;
  late final _exp = TextEditingController(text: a.s('expectativas'));
  late final _perf = TextEditingController(text: a.s('performance'));
  bool _salvando = false;

  @override
  void dispose() {
    _exp.dispose();
    _perf.dispose();
    super.dispose();
  }

  Future<void> _salvar() async {
    setState(() => _salvando = true);
    try {
      await ref.read(alinhamentoRepositoryProvider).acaoDia('salvarAnoRegistro', {
        'ano': a.ano,
        'expectativas': _exp.text,
        'performance': _perf.text,
      });
      ref.invalidate(anoProvider);
      ref.invalidate(anosProvider);
      ref.invalidate(ciclosResultadosProvider);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('🧭 Ano salvo')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
    if (mounted) setState(() => _salvando = false);
  }

  Widget _bloco(String titulo, Color cor, List<Widget> boxes, {String? status, Widget? extra}) => Container(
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
        ?extra,
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final perfD = a.m('performanceDetalhe');
    final livros = a.m('livros');
    final corr = a.m('corridas');
    final hab = a.m('habitos');
    final fin = a.m('financas');
    final orc = Map<String, dynamic>.from((fin['orcamento'] as Map?) ?? const {});
    final prod = a.m('produtos');
    final yt = a.m('youtube');
    final ig = a.m('instagram');
    final saldos = ((fin['meses'] as List?) ?? const []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
    final maxAbs = saldos.fold<double>(
      1,
      (m, s) => ((s['saldo'] as num?)?.abs().toDouble() ?? 0) > m ? (s['saldo'] as num).abs().toDouble() : m,
    );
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
                    onPressed: () => context.pushReplacement('/alinhamento/anos/${a.ano - 1}'),
                    icon: const Icon(Icons.chevron_left_rounded, color: Colors.white),
                  ),
                  Expanded(
                    child: Column(
                      children: [
                        Text('${a.ano}', style: alnText(24, weight: FontWeight.w900)),
                        Text(
                          'Data ${_ddmm(a.s('data'))} · Deadline ${_ddmm(a.s('deadline'))}'
                          '${a.n('diasRestantes') != null ? ' · faltam ${a.n('diasRestantes')} dias' : ''}',
                          style: alnText(12, color: kAlnTextSec),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => context.pushReplacement('/alinhamento/anos/${a.ano + 1}'),
                    icon: const Icon(Icons.chevron_right_rounded, color: Colors.white),
                  ),
                ],
              ),
              if (a.atual)
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: (a.n('progressoAno') ?? 0) / 100,
                    minHeight: 7,
                    color: _corAno,
                    backgroundColor: kAlnSurfaceAlt,
                  ),
                ),
              _divisor('Review'),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: _card(borda: kAlnPrimary.withValues(alpha: 0.5)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      controller: _exp,
                      minLines: 2,
                      maxLines: 6,
                      style: alnText(14),
                      decoration: alnInputDecoration(label: '🔭 Expectativas para o ano'),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _perf,
                      minLines: 2,
                      maxLines: 6,
                      style: alnText(14),
                      decoration: alnInputDecoration(label: '🏆 Performance (análise do ano)'),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        TextButton.icon(
                          onPressed: () => context.push('/alinhamento/revisar/ano?ano=${a.ano}'),
                          icon: const Icon(Icons.edit_note_rounded, size: 18),
                          label: Text(
                            a.revisado
                                ? 'Formulário da revisão anual${a.n('nota') != null ? ' · nota ${a.n('nota')}' : ''}'
                                : 'Formulário da revisão anual',
                          ),
                        ),
                        const Spacer(),
                        FilledButton(
                          onPressed: _salvando ? null : _salvar,
                          child: Text(_salvando ? 'Salvando…' : 'Salvar'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              _grade([
                _box('Performance do ano', a.s('statusPerformance') ?? '—', sub: 'hábitos · execução · metas'),
                _box('Hábitos', _v(perfD['habitos'], suf: '%')),
                _box('Execução', _v(perfD['execucao'], suf: '%')),
                _box('Metas anuais', _v(perfD['metas'], suf: '%')),
                _box(
                  '✨ Gratidão',
                  '${a.m('gratidao')['total'] ?? 0}',
                  sub: '${a.m('gratidao')['dias'] ?? 0} dias com gratidão',
                ),
              ]),
              if (a.l('metas').isNotEmpty) ...[
                const SizedBox(height: 10),
                for (final m in a.l('metas'))
                  Text(
                    '${m['atingidaEm'] != null ? '✅' : '🎯'} ${m['titulo']} · ${m['atingidaEm'] != null ? 100 : (m['progresso'] ?? 0)}%',
                    style: alnText(12.5),
                  ),
              ],
              const SizedBox(height: 12),
              secaoMetasCiclo(
                '🎯 Metas anuais (ritmo e níveis)',
                a.l('metasPlanner'),
                onPlanner: () => context.push('/alinhamento/metas-planner'),
                destaque: const ['jornada'],
              ),
              _divisor('KPIs'),
              _bloco(
                '📚 Livros',
                const Color(0xFF8B7CF6),
                [
                  _box('Livros', '${livros['total'] ?? 0}', sub: 'no ano'),
                  _box('Livros lidos', '${livros['lidos'] ?? 0}'),
                ],
                extra: ((livros['lista'] as List?) ?? const []).isEmpty
                    ? null
                    : Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            for (final l in ((livros['lista'] as List?) ?? const []).take(12))
                              Text(
                                '${(l as Map)['status'] == 'lido' ? '✅' : '📖'} ${l['titulo']}${l['autor'] != null ? ' · ${l['autor']}' : ''}',
                                style: alnText(12.5),
                              ),
                          ],
                        ),
                      ),
              ),
              _bloco('🏃 Corridas', _verde, [
                _box('Registros de corrida', '${corr['registros'] ?? 0}'),
                _box('Total km corridos', _v(corr['km'], suf: ' km')),
                _box('Horas correndo', _v(corr['horas'], suf: ' h')),
              ]),
              _bloco('💪 Hábitos', _verde, [
                _box('Check-ins', '${hab['feitos'] ?? 0}/${hab['esperados'] ?? 0}'),
              ], status: 'Status hábitos: ${a.s('statusHabitos') ?? ''}'),
              _bloco(
                '💰 Relatório financeiro',
                _verde,
                [
                  _box(
                    'Saldo anual total',
                    _brl(fin['saldoAnual']),
                    cor: ((fin['saldoAnual'] as num?) ?? 0) >= 0 ? _verde : _vermelho,
                  ),
                  _box('Saldo do mês', _brl(fin['saldoDoMes'])),
                  _box('Saldo médio mensal', _brl(fin['saldoMedioMensal'])),
                  _box(
                    'Orçamento gasto',
                    _v(orc['pct'], suf: '%'),
                    sub: '${_brl(orc['investido'])} de ${_brl(orc['orcado'])} (planos)',
                  ),
                ],
                status: 'Status finanças: ${fin['status'] ?? ''}',
                extra: saldos.every((s) => s['saldo'] == null)
                    ? Text(
                        'Lance receitas e despesas em cada mês (Meses → Finanças).',
                        style: alnText(11.5, color: kAlnTextSec),
                      )
                    : Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: SizedBox(
                          height: 70,
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              for (final (i, s) in saldos.indexed)
                                Expanded(
                                  child: GestureDetector(
                                    onTap: () => context.push('/alinhamento/resultados/mes?mes=${s['mes']}'),
                                    child: Column(
                                      mainAxisAlignment: MainAxisAlignment.end,
                                      children: [
                                        Container(
                                          height: s['saldo'] == null
                                              ? 2
                                              : 4 + 46 * ((s['saldo'] as num).abs() / maxAbs),
                                          margin: const EdgeInsets.symmetric(horizontal: 2),
                                          decoration: BoxDecoration(
                                            color: s['saldo'] == null
                                                ? kAlnBorder
                                                : ((s['saldo'] as num) >= 0 ? _verde : _vermelho),
                                            borderRadius: BorderRadius.circular(3),
                                          ),
                                        ),
                                        Text('${i + 1}', style: alnText(9.5, color: kAlnTextSec)),
                                      ],
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
              ),
              _bloco('🛍 Produtos (KPIs)', _corProd, [
                _box('Total de vendas', _v(prod['vendas'])),
                _box('Faturamento', _brl(prod['faturamento'])),
                _box('Lucro', _brl(prod['lucro'])),
              ], status: 'Status produtos: ${prod['status'] ?? ''}'),
              _bloco('▶️ YouTube (KPIs)', _corYt, [
                _box('Ganho de audiência', _v(yt['audiencia']), sub: 'inscritos'),
                _box('Views', _v(yt['views'])),
                _box('Receita YT', _brl(yt['receita'])),
                _box('Vídeos', _v(yt['videos'])),
              ], status: 'Status YouTube: ${yt['status'] ?? ''}'),
              _bloco('📸 Instagram (KPIs)', _corIg, [
                _box('Total de posts', _v(ig['posts'])),
                _box('Ganho de audiência', _v(ig['audiencia']), sub: 'seguidores'),
                _box('Visitas ao perfil', _v(ig['visitas'])),
                _box('Engajamento médio', _v(ig['engajamento'], suf: '%')),
              ], status: 'Status Instagram: ${ig['status'] ?? ''}'),
              Text(
                '${a.n('mesesComKpis') ?? 0}/12 meses com KPIs lançados. Os KPIs do ano somam os meses (Meses → KPIs).',
                style: alnText(11.5, color: kAlnTextSec),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
