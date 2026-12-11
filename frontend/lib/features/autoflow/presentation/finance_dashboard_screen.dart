import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/autoflow_providers.dart';
import '../data/models.dart';
import '../widgets/autoflow_scaffold.dart';

class FinanceDashboardScreen extends ConsumerWidget {
  const FinanceDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dashboardAsync = ref.watch(dashboardProvider);
    final installmentsAsync = ref.watch(installmentsProvider('overdue'));

    return AutoflowScaffold(
      title: 'Financeiro',
      currentIndex: 3,
      body: dashboardAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Erro: $e')),
        data: (dashboard) {
          return RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(dashboardProvider);
              ref.invalidate(installmentsProvider('overdue'));
            },
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Row(
                  children: [
                    Expanded(child: _StatCard(label: 'Em estoque', value: '${dashboard.stockCount}', sub: formatCurrency(dashboard.stockValue))),
                    const SizedBox(width: 12),
                    Expanded(child: _StatCard(label: 'Vendidos', value: '${dashboard.soldCount}', sub: formatCurrency(dashboard.soldValue))),
                  ],
                ),
                const SizedBox(height: 12),
                _StatCard(label: 'A receber (parcelas em aberto)', value: formatCurrency(dashboard.receivable)),
                const SizedBox(height: 20),
                Text('Aging de recebíveis', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                _AgingBar(overdue: dashboard.overdue, due30d: dashboard.due30d, dueLater: dashboard.dueLater),
                const SizedBox(height: 20),
                Text('Parcelas em atraso', style: Theme.of(context).textTheme.titleMedium),
                installmentsAsync.when(
                  loading: () => const LinearProgressIndicator(),
                  error: (e, _) => Text('Erro: $e'),
                  data: (installments) {
                    if (installments.isEmpty) return const Padding(padding: EdgeInsets.symmetric(vertical: 8), child: Text('Nenhuma parcela em atraso. 🎉'));
                    return Column(
                      children: installments
                          .map((i) => ListTile(
                                dense: true,
                                title: Text('${i.clientName ?? ''} — ${i.vehicleName ?? ''}'),
                                subtitle: Text('Venceu em ${i.dueDate}'),
                                trailing: Text(formatCurrency(i.expectedAmount), style: const TextStyle(color: Colors.red)),
                              ))
                          .toList(),
                    );
                  },
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({required this.label, required this.value, this.sub});
  final String label;
  final String value;
  final String? sub;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 4),
            Text(value, style: Theme.of(context).textTheme.headlineSmall),
            if (sub != null) Text(sub!, style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}

class _AgingBar extends StatelessWidget {
  const _AgingBar({required this.overdue, required this.due30d, required this.dueLater});
  final num overdue;
  final num due30d;
  final num dueLater;

  @override
  Widget build(BuildContext context) {
    final total = (overdue + due30d + dueLater).clamp(1, double.infinity);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: SizedBox(
            height: 16,
            child: Row(
              children: [
                Expanded(flex: (overdue / total * 100).round().clamp(0, 100), child: Container(color: Colors.red)),
                Expanded(flex: (due30d / total * 100).round().clamp(0, 100), child: Container(color: Colors.orange)),
                Expanded(flex: (dueLater / total * 100).round().clamp(1, 100), child: Container(color: Colors.green)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        Wrap(spacing: 16, children: [
          _Legend(color: Colors.red, label: 'Atrasado: ${formatCurrency(overdue)}'),
          _Legend(color: Colors.orange, label: 'Próx. 30d: ${formatCurrency(due30d)}'),
          _Legend(color: Colors.green, label: 'Depois: ${formatCurrency(dueLater)}'),
        ]),
      ],
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.label});
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Container(width: 10, height: 10, color: color),
      const SizedBox(width: 4),
      Text(label, style: Theme.of(context).textTheme.bodySmall),
    ]);
  }
}
