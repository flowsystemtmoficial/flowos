import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:flow_os/features/imobgrowth/data/imob_erp.dart';
import 'package:flow_os/features/imobgrowth/data/imobgrowth_repository.dart';
import 'package:flow_os/features/imobgrowth/presentation/erp/erp_export.dart';
import 'package:flow_os/features/imobgrowth/presentation/erp/erp_month_picker.dart';
import 'package:flow_os/features/imobgrowth/presentation/erp/erp_widgets.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_shell.dart';

/// Fluxo de caixa de seis meses e DRE do mês ou do ano.
class ErpReportsScreen extends ConsumerStatefulWidget {
  const ErpReportsScreen({super.key});

  @override
  ConsumerState<ErpReportsScreen> createState() => _ErpReportsScreenState();
}

class _ErpReportsScreenState extends ConsumerState<ErpReportsScreen> {
  String _month = erpIso(DateTime.now()).substring(0, 7);
  String _basis = 'cash';
  bool _year = false;

  @override
  Widget build(BuildContext context) {
    final from = _year ? '${_month.substring(0, 4)}-01' : _month;
    final to = _year ? '${_month.substring(0, 4)}-12' : _month;
    final period = _year ? _month.substring(0, 4) : erpMonth(_month);
    return ErpPage(
      title: 'Fluxo e DRE',
      tab: '/imobgrowth/gestao/dre',
      children: [
        ErpMonthPicker(month: _month, onChanged: (m) => setState(() => _month = m)),
        Text('Fluxo de caixa', style: imobText(16, weight: FontWeight.w800)),
        ...erpAsync(ref.watch(erpQueryProvider(erpQ('imob:erpCashFlow', {'from': _month}))), (data) {
          final rows = erpRows(data);
          return [
            for (final r in rows)
              ErpCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(erpMonth(erpStr(r['month'])), style: imobText(14, weight: FontWeight.w800)),
                  Text('Realizado: entrou ${erpMoney(erpNum(r['in']))} · saiu ${erpMoney(erpNum(r['out']))}', style: imobText(12.5)),
                  Text(
                    'Previsto: entra ${erpMoney(erpNum(r['forecastIn']))} · sai ${erpMoney(erpNum(r['forecastOut']))}',
                    style: imobText(12.5, color: context.imob.textSec),
                  ),
                  Text(
                    'Saldo do mês: ${erpMoney(erpNum(r['in']) + erpNum(r['forecastIn']) - erpNum(r['out']) - erpNum(r['forecastOut']))}',
                    style: imobText(13, weight: FontWeight.w700),
                  ),
                ]),
              ),
            _exports(
              'Fluxo de caixa',
              const ['Mês', 'Entradas', 'Saídas', 'Previsto entrar', 'Previsto sair'],
              [
                for (final r in rows)
                  [erpMonth(erpStr(r['month'])), for (final k in ['in', 'out', 'forecastIn', 'forecastOut']) erpMoney(erpNum(r[k]))],
              ],
            ),
          ];
        }),
        Text('DRE gerencial', style: imobText(16, weight: FontWeight.w800)),
        Wrap(spacing: 8, runSpacing: 8, children: [
          SegmentedButton<String>(
            segments: const [ButtonSegment(value: 'cash', label: Text('Caixa')), ButtonSegment(value: 'accrual', label: Text('Competência'))],
            selected: {_basis},
            onSelectionChanged: (s) => setState(() => _basis = s.first),
          ),
          SegmentedButton<bool>(
            segments: const [ButtonSegment(value: false, label: Text('Mês')), ButtonSegment(value: true, label: Text('Ano'))],
            selected: {_year},
            onSelectionChanged: (s) => setState(() => _year = s.first),
          ),
        ]),
        ...erpAsync(ref.watch(erpQueryProvider(erpQ('imob:erpDre', {'from': from, 'to': to, 'basis': _basis}))), (data) {
          final d = data as Map;
          final revenues = erpRows(d['revenues']);
          final expenses = erpRows(d['expenses']);
          Widget line(String label, double value, {bool strong = false}) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(children: [
                  Expanded(child: Text(label, style: imobText(13, weight: strong ? FontWeight.w800 : FontWeight.w500))),
                  Text(erpMoney(value), style: imobText(13, weight: strong ? FontWeight.w900 : FontWeight.w600)),
                ]),
              );
          return [
            ErpCard(
              child: Column(children: [
                line('Receitas', erpNum(d['revenue']), strong: true),
                for (final r in revenues) line('   ${erpStr(r['name'])}', erpNum(r['total'])),
                const Divider(),
                line('Despesas', erpNum(d['expense']), strong: true),
                for (final r in expenses) line('   ${erpStr(r['name'])}', erpNum(r['total'])),
                const Divider(),
                line('Resultado', erpNum(d['result']), strong: true),
              ]),
            ),
            Text('Aluguéis e repasses são dinheiro de terceiros e não entram na DRE.', style: imobText(12, color: context.imob.textSec)),
            _exports('DRE $period', const ['Conta', 'Valor'], [
              for (final r in revenues) [erpStr(r['name']), erpMoney(erpNum(r['total']))],
              ['Total de receitas', erpMoney(erpNum(d['revenue']))],
              for (final r in expenses) [erpStr(r['name']), erpMoney(erpNum(r['total']))],
              ['Total de despesas', erpMoney(erpNum(d['expense']))],
              ['Resultado', erpMoney(erpNum(d['result']))],
            ]),
          ];
        }),
      ],
    );
  }

  Widget _exports(String title, List<String> headers, List<List<String>> rows) => Wrap(spacing: 8, children: [
        OutlinedButton(
          onPressed: () => erpShareTablePdf(title, ref.read(imobMyTenantProvider).valueOrNull?.name ?? 'Imobiliária', headers, rows),
          child: const Text('PDF'),
        ),
        OutlinedButton(onPressed: () => erpSaveCsv(context, title, [headers, ...rows]), child: const Text('CSV')),
      ]);
}
