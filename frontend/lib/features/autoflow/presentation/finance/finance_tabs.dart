import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/autoflow_providers.dart';
import '../../data/models.dart';
import '../../widgets/common.dart';
import '../../widgets/installments_table.dart';
import '../../widgets/sale_card.dart';
import 'hide_values.dart';
import 'month_chart.dart';

const _pageSize = 30;

class FinanceOverviewTab extends ConsumerWidget {
  const FinanceOverviewTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final money = ref.watch(moneyProvider);
    final primary = Theme.of(context).colorScheme.primary;

    return AsyncView(
      ref.watch(financeOverviewProvider),
      builder: (data) {
        final stats = asJson(data['stats']);
        final payments = asJson(data['payments']);
        final profit = asJson(stats['monthlyProfit']);
        final projection = asJson(data['projection']);
        return PageList(
          children: [
            StatGrid([
              (label: 'Total investido', value: money(stats['totalInvested'] as num), hint: null),
              (
                label: 'Em estoque',
                value: money(stats['stockCost'] as num),
                hint: '${stats['inStock']} veículo(s) · FIPE ${money(stats['stockFipe'] as num)}',
              ),
              (label: 'Lucro total', value: money(stats['totalProfit'] as num), hint: '${stats['sold']} vendido(s)'),
            ]),
            const SizedBox(height: 12),
            SectionCard(
              title: 'Lucro por mês · ${money(profit['totalInPeriod'] as num)}',
              children: [
                MonthChart(
                  rows: asJsonList(profit['history']),
                  series: [(key: 'profit', label: 'Lucro', color: primary)],
                  money: money,
                ),
              ],
            ),
            Text('Pagamentos de clientes', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            StatGrid([
              (
                label: 'Parcelas em atraso',
                value: money(payments['overdueAmount'] as num),
                hint: '${payments['overdueCount']} parcela(s)',
              ),
              (
                label: 'A receber este mês',
                value: money(payments['dueThisMonth'] as num),
                hint: '${payments['dueThisMonthCount']} parcela(s)',
              ),
              (
                label: 'Recebido este mês',
                value: money(payments['received'] as num),
                hint: '${payments['receivedCount']} parcela(s)',
              ),
            ]),
            const SizedBox(height: 12),
            SectionCard(
              title: 'A receber nos próximos 12 meses · ${money(projection['totalInPeriod'] as num)}',
              children: [
                MonthChart(
                  rows: asJsonList(projection['history']),
                  series: [(key: 'amount', label: 'A receber', color: primary)],
                  money: money,
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}

class FinanceInstallmentsTab extends ConsumerStatefulWidget {
  const FinanceInstallmentsTab({super.key});

  @override
  ConsumerState<FinanceInstallmentsTab> createState() => _FinanceInstallmentsTabState();
}

class _FinanceInstallmentsTabState extends ConsumerState<FinanceInstallmentsTab> {
  String? _status;
  String? _month;
  int _limit = _pageSize;

  @override
  Widget build(BuildContext context) {
    final money = ref.watch(moneyProvider);
    final now = isoDate(DateTime.now()).substring(0, 7);
    // 12 meses para trás e 24 para a frente.
    final months = [for (var i = 24; i >= -12; i--) addMonths('$now-01', i).substring(0, 7)];

    return PageList(
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            for (final option in const [(null, 'Todas'), ('pending', 'Pendentes'), ('overdue', 'Atrasadas'), ('paid', 'Pagas')])
              ChoiceChip(
                label: Text(option.$2),
                selected: _status == option.$1,
                onSelected: (_) => setState(() {
                  _status = option.$1;
                  _limit = _pageSize;
                }),
              ),
            DropdownButton<String?>(
              value: _month,
              items: [
                const DropdownMenuItem(value: null, child: Text('Todos os meses')),
                for (final m in months) DropdownMenuItem(value: m, child: Text('${m.substring(5)}/${m.substring(0, 4)}')),
              ],
              onChanged: (v) => setState(() {
                _month = v;
                _limit = _pageSize;
              }),
            ),
          ],
        ),
        const SizedBox(height: 8),
        AsyncView(
          ref.watch(installmentPageProvider((status: _status, dueMonth: _month, limit: _limit))),
          builder: (data) => Column(
            children: [
              InstallmentsTable(data.items, showClient: true, showVehicle: true, money: money),
              if (data.hasMore)
                TextButton(onPressed: () => setState(() => _limit += _pageSize), child: const Text('Carregar mais')),
            ],
          ),
        ),
      ],
    );
  }
}

class FinanceContractsTab extends ConsumerStatefulWidget {
  const FinanceContractsTab({super.key});

  @override
  ConsumerState<FinanceContractsTab> createState() => _FinanceContractsTabState();
}

class _FinanceContractsTabState extends ConsumerState<FinanceContractsTab> {
  String? _status;
  int _limit = _pageSize;

  @override
  Widget build(BuildContext context) {
    final money = ref.watch(moneyProvider);
    return PageList(
      children: [
        Wrap(
          spacing: 8,
          children: [
            for (final option in <(String?, String)>[
              (null, 'Todos'),
              for (final e in saleStatusLabels.entries) (e.key, e.value),
            ])
              ChoiceChip(
                label: Text(option.$2),
                selected: _status == option.$1,
                onSelected: (_) => setState(() {
                  _status = option.$1;
                  _limit = _pageSize;
                }),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => context.push('/autoflow/vendas/nova'),
            icon: const Icon(Icons.add),
            label: const Text('Registrar venda'),
          ),
        ),
        AsyncView(
          ref.watch(salePageProvider((status: _status, limit: _limit))),
          builder: (data) => Column(
            children: [
              if (data.items.isEmpty) const EmptyState('Nenhum contrato.'),
              for (final sale in data.items) SectionCard(children: [SaleHeader(sale, showClient: true, money: money)]),
              if (data.hasMore)
                TextButton(onPressed: () => setState(() => _limit += _pageSize), child: const Text('Carregar mais')),
            ],
          ),
        ),
      ],
    );
  }
}

class FinanceCashFlowTab extends ConsumerWidget {
  const FinanceCashFlowTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final money = ref.watch(moneyProvider);
    final scheme = Theme.of(context).colorScheme;

    return AsyncView(
      ref.watch(cashFlowProvider),
      builder: (data) {
        final history = asJsonList(data['history']);
        return PageList(
          children: [
            StatGrid([
              (label: 'Entradas', value: money(data['totalInflows'] as num), hint: null),
              (label: 'Saídas', value: money(data['totalOutflows'] as num), hint: null),
              (label: 'Saldo', value: money(data['totalNet'] as num), hint: '12 meses'),
            ]),
            const SizedBox(height: 12),
            SectionCard(
              children: [
                MonthChart(
                  rows: history,
                  series: [
                    (key: 'inflows', label: 'Entradas', color: Colors.green),
                    (key: 'outflows', label: 'Saídas', color: scheme.error),
                  ],
                  money: money,
                ),
              ],
            ),
            SectionCard(
              title: 'Por mês',
              children: [
                for (final row in history.reversed)
                  InfoRow(
                    '${row['label']}/${(row['month'] as String).substring(0, 4)} · '
                    '+${money(row['inflows'] as num)} −${money(row['outflows'] as num)}',
                    money(row['net'] as num),
                    color: (row['net'] as num) < 0 ? scheme.error : null,
                  ),
              ],
            ),
          ],
        );
      },
    );
  }
}

class FinanceAgingTab extends ConsumerWidget {
  const FinanceAgingTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final money = ref.watch(moneyProvider);

    return AsyncView(
      ref.watch(agingProvider),
      builder: (data) {
        final installments = asJsonList(data['installments']).map(AutoInstallment.fromJson).toList();
        final days = {for (final i in installments) i.id: i.json['daysOverdue']};
        return PageList(
          children: [
            StatGrid([
              for (final bucket in asJsonList(data['buckets']))
                (
                  label: bucket['label'] as String,
                  value: money(bucket['totalAmount'] as num),
                  hint: '${bucket['count']} parcela(s)',
                ),
            ]),
            const SizedBox(height: 12),
            SectionCard(
              title: 'Em atraso: ${money(data['totalOverdue'] as num)} (${data['totalCount']})',
              children: [
                for (final item in installments) ...[
                  Text('${item.clientName} · ${item.vehicleName} · ${days[item.id]} dia(s) de atraso'),
                  InstallmentsTable([item], money: money),
                ],
                if (installments.isEmpty) const Text('Nenhuma parcela em atraso.'),
              ],
            ),
          ],
        );
      },
    );
  }
}
