import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:flow_os/features/imobgrowth/data/imobgrowth_repository.dart';
import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart';

const _kAccent = Color(0xFF0EA5E9);

String _pct(double? v) => v == null ? '—' : '${v.toStringAsFixed(v % 1 == 0 ? 0 : 1)}%';

/// Triforce › ImobGrowth › KPIs: receita, retenção, ativação e funil de prospecção num só lugar.
class TriforceImobGrowthKpisScreen extends ConsumerWidget {
  const TriforceImobGrowthKpisScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(imobKpisProvider);
    return AlnScaffold(
      navIndex: AlnBottomNav.infraIa,
      backgroundColor: kAlnBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        title: Row(children: [
          const Icon(Icons.insights_rounded, color: _kAccent),
          const SizedBox(width: 10),
          Flexible(child: Text('ImobGrowth · KPIs', style: alnText(18, weight: FontWeight.w800))),
        ]),
        actions: [
          IconButton(
            tooltip: 'Atualizar',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () => ref.invalidate(imobKpisProvider),
          ),
        ],
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('Erro ao carregar KPIs: $e', style: alnText(13, color: Colors.redAccent)),
          ),
        ),
        data: (k) => ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 120),
          children: [
            _Group('Receita', [
              _Tile('MRR', imobBrl(k.mrr), '${k.payingCount} pagantes'),
              _Tile('Ticket médio', imobBrl(k.arpu), 'por cliente pagante'),
              _Tile('Em atraso', imobBrl(k.lateValue), '${k.lateCount} cliente(s)',
                  color: k.lateCount > 0 ? const Color(0xFFEF4444) : null),
            ]),
            _Group('Retenção e ativação', [
              _Tile('Clientes ativos', '${k.activeCount}', '${k.trialingCount} em teste grátis'),
              _Tile('Churn 30 dias', _pct(k.churn30Pct), '${k.canceled30Count} cancelamento(s)'),
              _Tile('Ativação', _pct(k.activationPct), 'ativos com ao menos 1 imóvel'),
              _Tile('Teste → pago', _pct(k.trialConversionPct), 'testes encerrados que pagaram'),
              _Tile('Em risco', '${k.atRiskCount}', 'sem abrir o app há 14+ dias',
                  color: k.atRiskCount > 0 ? const Color(0xFFF59E0B) : null),
            ]),
            _Funnel(funnel: k.funnel),
            if (k.collected.isNotEmpty) _Collected(items: k.collected),
          ],
        ),
      ),
    );
  }
}

class _Group extends StatelessWidget {
  final String title;
  final List<Widget> tiles;
  const _Group(this.title, this.tiles);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title.toUpperCase(), style: alnText(11, weight: FontWeight.w800, color: kAlnTextSec)),
          const SizedBox(height: 8),
          Wrap(spacing: 10, runSpacing: 10, children: tiles),
        ]),
      );
}

class _Tile extends StatelessWidget {
  final String label;
  final String value;
  final String hint;
  final Color? color;
  const _Tile(this.label, this.value, this.hint, {this.color});

  @override
  Widget build(BuildContext context) => Container(
        width: 200,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: kAlnSurface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: kAlnBorder),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: alnText(12, color: kAlnTextSec)),
          const SizedBox(height: 4),
          Text(value, style: alnText(22, weight: FontWeight.w900, color: color ?? Colors.white)),
          const SizedBox(height: 2),
          Text(hint, style: alnText(11, color: kAlnTextSec)),
        ]),
      );
}

/// Funil de prospecção: leads do ImobGrowth por estágio do CRM.
class _Funnel extends StatelessWidget {
  final Map<String, dynamic> funnel;
  const _Funnel({required this.funnel});

  int _n(String k) => (funnel[k] as num?)?.toInt() ?? 0;

  @override
  Widget build(BuildContext context) {
    final total = _n('total');
    const stages = [
      ('novo', 'Novos'),
      ('contatado', 'Contatados'),
      ('interessado', 'Interessados'),
      ('demo', 'Demo'),
      ('cliente', 'Clientes'),
      ('perdido', 'Perdidos'),
    ];
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('FUNIL DE PROSPECÇÃO', style: alnText(11, weight: FontWeight.w800, color: kAlnTextSec)),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: kAlnSurface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: kAlnBorder),
          ),
          child: total == 0
              ? Text('Nenhum lead do ImobGrowth ainda. Importe pela Extração Maps.', style: alnText(12.5, color: kAlnTextSec))
              : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  for (final (key, label) in stages)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(children: [
                        SizedBox(width: 96, child: Text(label, style: alnText(12.5))),
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: LinearProgressIndicator(
                              value: _n(key) / total,
                              minHeight: 10,
                              backgroundColor: Colors.white10,
                              color: key == 'perdido' ? kAlnTextSec : _kAccent,
                            ),
                          ),
                        ),
                        SizedBox(width: 40, child: Text('${_n(key)}', textAlign: TextAlign.right, style: alnText(12.5, weight: FontWeight.w700))),
                      ]),
                    ),
                  const SizedBox(height: 4),
                  Text(
                    'Contatados: ${_pct((funnel['contactRatePct'] as num?)?.toDouble())} dos leads · '
                    'Fechamento: ${_pct((funnel['winRatePct'] as num?)?.toDouble())} dos contatados',
                    style: alnText(12, color: kAlnTextSec),
                  ),
                ]),
        ),
      ]),
    );
  }
}

/// Valor recebido por mês (faturas PIX pagas).
class _Collected extends StatelessWidget {
  final List<({String month, double total})> items;
  const _Collected({required this.items});

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('RECEBIDO POR PIX', style: alnText(11, weight: FontWeight.w800, color: kAlnTextSec)),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: kAlnSurface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: kAlnBorder),
          ),
          child: Column(children: [
            for (final r in items)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(children: [
                  Text(r.month, style: alnText(12.5, color: kAlnTextSec)),
                  const Spacer(),
                  Text(imobBrl(r.total), style: alnText(13, weight: FontWeight.w700)),
                ]),
              ),
          ]),
        ),
      ]);
}
