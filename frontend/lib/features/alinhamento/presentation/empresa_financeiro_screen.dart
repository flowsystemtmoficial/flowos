import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:flow_os/features/alinhamento/data/bu_metrics_io.dart';
import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart';
import 'bu_panel_section.dart' show buOverviewProvider;
import 'infra_overview_screen.dart' show buBrl;
import 'infra_workspace_config.dart';

/// Rota de Empresa → Financeiro.
const kEmpresaFinanceiroRota = '/alinhamento/operacao/empresa/financeiro';

const _verde = Color(0xFF22C55E);

String _pct(double v) => '${v.toStringAsFixed(v == v.roundToDouble() ? 0 : 2).replaceAll('.', ',')}%';

String _margem(double mrr, double margem) =>
    mrr > 0 ? '${(margem / mrr * 100).toStringAsFixed(1).replaceAll('.', ',')}%' : '—';

/// Empresa › Financeiro: o dinheiro de todas as infras e a parte do lucro que vai para o dono.
class EmpresaFinanceiroScreen extends ConsumerWidget {
  const EmpresaFinanceiroScreen({super.key});

  BoxDecoration _box([Color? borda]) => BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borda ?? kAlnBorder),
      );

  Widget _kpi(String label, String value, {Color? color}) => Container(
        width: 190,
        padding: const EdgeInsets.all(14),
        decoration: _box(),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: alnText(12, color: kAlnTextSec)),
          const SizedBox(height: 6),
          Text(value, style: alnText(22, weight: FontWeight.w800, color: color ?? Colors.white)),
        ]),
      );

  Widget _line(String label, String value, {Color? color}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          Expanded(child: Text(label, style: alnText(12, color: kAlnTextSec))),
          Text(value, style: alnText(13, weight: FontWeight.w700, color: color ?? Colors.white)),
        ]),
      );

  Future<void> _editarPct(BuildContext context, WidgetRef ref, double atual) async {
    final messenger = ScaffoldMessenger.of(context);
    var texto = atual == 0 ? '' : _pct(atual).replaceAll('%', '');
    final pct = await showDialog<double>(
      context: context,
      builder: (ctx) {
        String? erro;
        return StatefulBuilder(builder: (ctx, setState) {
          void salvar() {
            final v = double.tryParse(texto.trim().replaceAll(',', '.'));
            if (v == null || v < 0 || v > 100) {
              setState(() => erro = 'Informe um número de 0 a 100.');
              return;
            }
            Navigator.pop(ctx, v);
          }

          return AlertDialog(
            backgroundColor: kAlnSurface,
            title: Text('Sua parte do lucro', style: alnText(16, weight: FontWeight.w800)),
            content: TextFormField(
              initialValue: texto,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              style: alnText(14),
              decoration: InputDecoration(suffixText: '%', hintText: '20', errorText: erro),
              onChanged: (v) => texto = v,
              onFieldSubmitted: (_) => salvar(),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
              FilledButton(onPressed: salvar, child: const Text('Salvar')),
            ],
          );
        });
      },
    );
    if (pct == null || !context.mounted) return;
    try {
      await ref.read(buMetricsApiProvider).saveOwnerShare(pct);
      if (context.mounted) ref.invalidate(buOverviewProvider);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Não foi possível salvar o percentual: $e')));
    }
  }

  Widget _suaParte(BuildContext context, WidgetRef ref, BuOverview d) {
    final lucro = d.total.margemMensal;
    // Prejuízo não vira valor a pagar.
    final parte = math.max(0.0, lucro) * d.ownerSharePct / 100;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: _box(_verde.withValues(alpha: 0.45)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text('Sua parte: ${_pct(d.ownerSharePct)} do lucro', style: alnText(13, color: kAlnTextSec))),
          TextButton.icon(
            onPressed: () => _editarPct(context, ref, d.ownerSharePct),
            icon: const Icon(Icons.edit_outlined, size: 16),
            label: const Text('Definir %'),
          ),
        ]),
        Text('${buBrl(parte)} por mês', style: alnText(32, weight: FontWeight.w800, color: _verde)),
        const SizedBox(height: 10),
        _line('Em 12 meses, no ritmo atual', buBrl(parte * 12)),
        _line('Fica na empresa por mês', buBrl(lucro - parte), color: lucro - parte < 0 ? Colors.redAccent : null),
        if (lucro <= 0) ...[
          const SizedBox(height: 6),
          Text('Sem lucro neste momento, então não há valor a pagar.', style: alnText(11, color: kAlnTextSec)),
        ],
      ]),
    );
  }

  Widget _infra(BuildContext context, BuMetrics m) {
    final cfg = InfraWorkspaceConfig.byKey(m.key);
    final accent = cfg?.accent ?? kAlnPrimary;
    final prejuizo = m.margemMensal < 0;
    return Container(
      width: 300,
      padding: const EdgeInsets.all(14),
      decoration: _box((prejuizo ? Colors.redAccent : accent).withValues(alpha: 0.45)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(cfg?.icon ?? Icons.hub_rounded, color: accent, size: 20),
          const SizedBox(width: 8),
          Expanded(child: Text(m.nome, style: alnText(15, weight: FontWeight.w800))),
        ]),
        const SizedBox(height: 8),
        _line('MRR', buBrl(m.mrr), color: accent),
        _line('Custo mensal', buBrl(m.custoMensal)),
        _line('Lucro mensal', buBrl(m.margemMensal), color: prejuizo ? Colors.redAccent : _verde),
        _line('Margem', _margem(m.mrr, m.margemMensal)),
        _line('Clientes ativos', '${m.clientesAtivos}'),
        _line('Inadimplentes', '${m.inadimplentes}', color: m.inadimplentes > 0 ? Colors.redAccent : null),
        if (cfg != null)
          Wrap(spacing: 4, children: [
            TextButton(onPressed: () => context.go('${cfg.basePath}/financeiro/visao-geral'), child: const Text('Financeiro')),
            TextButton(onPressed: () => context.go('${cfg.basePath}/financeiro'), child: const Text('Custos')),
          ]),
      ]),
    );
  }

  /// Caixa realizado somado das infras, mês a mês. Informativo: não entra na parte do dono.
  Widget _caixa(BuOverview d) {
    final meses = <String, (double, double)>{};
    for (final bu in d.bus) {
      for (final m in bu.dre) {
        final (receita, custo) = meses[m.mes] ?? (0.0, 0.0);
        meses[m.mes] = (receita + m.receita, custo + m.custo);
      }
    }
    final chaves = meses.keys.toList()..sort();
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: _box(),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Caixa realizado (6 meses)', style: alnText(15, weight: FontWeight.w800)),
        const SizedBox(height: 8),
        for (final mes in chaves)
          _line(
            '${mes.split('-').reversed.join('/')} · entrou ${buBrl(meses[mes]!.$1)} · saiu ${buBrl(meses[mes]!.$2)}',
            buBrl(meses[mes]!.$1 - meses[mes]!.$2),
            color: meses[mes]!.$1 - meses[mes]!.$2 < 0 ? Colors.redAccent : null,
          ),
        const SizedBox(height: 6),
        Text('Só lançamentos marcados como realizados. Não entra no cálculo da sua parte.', style: alnText(11, color: kAlnTextSec)),
      ]),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final overview = ref.watch(buOverviewProvider);
    return AlnScaffold(
      navIndex: AlnBottomNav.operacao,
      backgroundColor: kAlnBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        title: Text('Empresa · Financeiro', style: alnText(18, weight: FontWeight.w800)),
        actions: [
          IconButton(
            onPressed: () => ref.invalidate(buOverviewProvider),
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Atualizar',
          ),
        ],
      ),
      body: overview.when(
        loading: () => const Center(child: CircularProgressIndicator(color: kAlnPrimary)),
        error: (e, _) => Center(
          child: Text('Não foi possível carregar o financeiro.\n$e', textAlign: TextAlign.center, style: alnText(13, color: Colors.redAccent)),
        ),
        data: (d) => ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 96), children: [
          _suaParte(context, ref, d),
          const SizedBox(height: 20),
          Text('Todas as infras', style: alnText(16, weight: FontWeight.w800)),
          const SizedBox(height: 10),
          Wrap(spacing: 12, runSpacing: 12, children: [
            _kpi('MRR', buBrl(d.total.mrr)),
            _kpi('Custo mensal', buBrl(d.total.custoMensal)),
            _kpi('Lucro mensal', buBrl(d.total.margemMensal), color: d.total.margemMensal < 0 ? Colors.redAccent : _verde),
            _kpi('Margem', _margem(d.total.mrr, d.total.margemMensal)),
            _kpi('Clientes ativos', '${d.total.clientesAtivos}'),
            _kpi('Inadimplentes', '${d.total.inadimplentes}', color: d.total.inadimplentes > 0 ? Colors.redAccent : null),
          ]),
          const SizedBox(height: 20),
          Text('Por infra', style: alnText(16, weight: FontWeight.w800)),
          const SizedBox(height: 10),
          Wrap(spacing: 12, runSpacing: 12, children: [for (final m in d.bus) _infra(context, m)]),
          const SizedBox(height: 20),
          _caixa(d),
          const SizedBox(height: 12),
          Text(
            'Lucro estimado = MRR − custo mensal. Entram as infras do sistema e os custos ligados a elas em Financeiro › Custos (anual ÷ 12, custo único fora).',
            style: alnText(11, color: kAlnTextSec),
          ),
        ]),
      ),
    );
  }
}
