import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../data/autoflow_providers.dart';
import '../data/models.dart';
import '../widgets/autoflow_scaffold.dart';

class SalesScreen extends ConsumerWidget {
  const SalesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final salesAsync = ref.watch(salesProvider);

    return AutoflowScaffold(
      title: 'Vendas',
      currentIndex: 2,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/autoflow/vendas/nova'),
        icon: const Icon(Icons.add),
        label: const Text('Venda'),
      ),
      body: salesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Erro: $e')),
        data: (sales) {
          if (sales.isEmpty) return const Center(child: Text('Nenhuma venda registrada ainda.'));
          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(salesProvider),
            child: ListView.builder(
              itemCount: sales.length,
              itemBuilder: (context, index) {
                final s = sales[index];
                return Card(
                  margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  child: ListTile(
                    onTap: () => context.push('/autoflow/vendas/${s.id}'),
                    title: Text(s.vehicleName ?? s.vehicleId),
                    subtitle: Text('${s.clientName ?? ''} · ${s.installmentCount}x'),
                    trailing: Text(formatCurrency(s.totalAmount)),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}

class SaleInstallmentsScreen extends ConsumerWidget {
  const SaleInstallmentsScreen({super.key, required this.saleId});
  final String saleId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final installmentsAsync = ref.watch(saleInstallmentsProvider(saleId));

    return Scaffold(
      appBar: AppBar(title: const Text('Parcelas da venda')),
      body: installmentsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Erro: $e')),
        data: (installments) => ListView.builder(
          itemCount: installments.length,
          itemBuilder: (context, index) {
            final i = installments[index];
            final isPending = i.status == 'pending' || i.status == 'overdue';
            return ListTile(
              title: Text('Parcela ${i.installmentNumber} — vence ${i.dueDate}'),
              subtitle: Text(i.statusLabel),
              trailing: Text(formatCurrency(i.expectedAmount)),
              onTap: isPending
                  ? () => _showInstallmentActions(context, ref, i)
                  : null,
            );
          },
        ),
      ),
    );
  }

  Future<void> _showInstallmentActions(BuildContext context, WidgetRef ref, AutoInstallment installment) async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.check_circle_outline),
              title: const Text('Marcar como paga'),
              onTap: () => Navigator.pop(context, 'pay'),
            ),
            ListTile(
              leading: const Icon(Icons.qr_code),
              title: const Text('Gerar cobrança Pix (InfinityPay)'),
              onTap: () => Navigator.pop(context, 'pix'),
            ),
          ],
        ),
      ),
    );

    if (choice == 'pay') {
      await ref.read(autoflowApiProvider).markInstallmentPaid(installment.id, paidAmount: installment.expectedAmount);
      ref.invalidate(saleInstallmentsProvider(saleId));
    } else if (choice == 'pix' && context.mounted) {
      try {
        final charge = await ref.read(autoflowApiProvider).createInfinityPayCharge(installment.id);
        final url = charge['checkoutUrl']?.toString();
        if (context.mounted) {
          await showDialog(
            context: context,
            builder: (context) => AlertDialog(
              title: const Text('Cobrança Pix gerada'),
              content: url != null && url.isNotEmpty
                  ? SizedBox(width: 220, height: 220, child: QrImageView(data: url, size: 200))
                  : const Text('Cobrança criada. Consulte o status na InfinityPay.'),
              actions: [
                TextButton(onPressed: () => Navigator.pop(context), child: const Text('Fechar')),
              ],
            ),
          );
        }
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erro ao gerar cobrança: $e')));
        }
      }
    }
  }
}
