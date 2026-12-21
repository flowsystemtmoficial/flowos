import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../widgets/autoflow_scaffold.dart';
import 'finance/finance_tabs.dart';
import 'finance/hide_values.dart';

class FinanceDashboardScreen extends ConsumerWidget {
  const FinanceDashboardScreen({super.key, this.initialTab});

  /// visao | parcelas | contratos | caixa | inadimplencia
  final String? initialTab;

  static const _tabs = [
    ('visao', 'Visão geral', 'Investimento, lucro, recebíveis e projeções', FinanceOverviewTab()),
    ('parcelas', 'Parcelas', 'Todas as parcelas da agência com filtros e ações', FinanceInstallmentsTab()),
    ('contratos', 'Contratos', 'Contratos de venda ativos, quitados e cancelados', FinanceContractsTab()),
    ('caixa', 'Fluxo de caixa', 'Entradas de pagamentos vs saídas de custos por mês', FinanceCashFlowTab()),
    ('inadimplencia', 'Inadimplência', 'Parcelas em atraso por faixa de dias', FinanceAgingTab()),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hidden = ref.watch(hideValuesProvider);
    final initial = _tabs.indexWhere((t) => t.$1 == initialTab);

    return DefaultTabController(
      key: ValueKey(initialTab),
      length: _tabs.length,
      initialIndex: initial < 0 ? 0 : initial,
      child: AutoflowScaffold(
        title: 'Financeiro',
        section: AutoflowSection.finance,
        actions: [
          IconButton(
            tooltip: hidden ? 'Mostrar valores' : 'Esconder valores',
            icon: Icon(hidden ? Icons.visibility_off_outlined : Icons.visibility_outlined),
            onPressed: () => ref.read(hideValuesProvider.notifier).toggle(),
          ),
        ],
        bottom: TabBar(
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          tabs: [for (final t in _tabs) Tab(text: t.$2)],
        ),
        body: TabBarView(
          children: [
            for (final t in _tabs)
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                    child: Text(t.$3, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall),
                  ),
                  Expanded(child: t.$4),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
