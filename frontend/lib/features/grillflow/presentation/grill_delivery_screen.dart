import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/config/app_config.dart';
import '../../../core/widgets/flow_header.dart';
import 'grill_theme.dart';
import 'widgets/grill_page_scaffold.dart';
import 'providers/grill_delivery_provider.dart';
import 'providers/grill_menu_provider.dart';
import 'providers/grill_pdv_config_provider.dart';
import 'providers/grill_caixa_provider.dart';
import 'widgets/grill_caixa_closed_banner.dart';
import 'widgets/grill_payment_dialog.dart';

const _kTextSec = Color(0xFFC5C6C7);

class GrillDeliveryScreen extends ConsumerStatefulWidget {
  const GrillDeliveryScreen({super.key});

  @override
  ConsumerState<GrillDeliveryScreen> createState() => _GrillDeliveryScreenState();
}

class _GrillDeliveryScreenState extends ConsumerState<GrillDeliveryScreen> {
  final _currency = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');

  Future<void> _novoPedido() async {
    if (!guardGrillCaixaOpen(ref, context)) return;

    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final addressCtrl = TextEditingController();
    final feeCtrl = TextEditingController(text: '5.00');
    final Map<String, int> selected = {};

    final produtos = (ref.read(grillMenuProvider).valueOrNull ?? [])
        .where((p) => p.ativo)
        .toList();
    var busca = '';

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) {
          final termo = busca.trim().toLowerCase();
          final visiveis = produtos.where((p) => p.nome.toLowerCase().contains(termo)).toList();
          return AlertDialog(
            backgroundColor: const Color(0xFF1F2833),
            title: const Text('Novo Delivery', style: TextStyle(color: Colors.white)),
            content: SizedBox(
              width: 400,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _field(nameCtrl, 'Nome do cliente'),
                    _field(phoneCtrl, 'Telefone'),
                    _field(addressCtrl, 'Endereço', maxLines: 2),
                    _field(feeCtrl, 'Taxa entrega (R\$)', isNumber: true),
                    const SizedBox(height: 12),
                    TextField(
                      style: const TextStyle(color: Colors.white),
                      decoration: const InputDecoration(
                        labelText: 'Buscar item',
                        labelStyle: TextStyle(color: _kTextSec),
                        prefixIcon: Icon(Icons.search, size: 18, color: Colors.white54),
                      ),
                      onChanged: (v) => setDlg(() => busca = v),
                    ),
                    if (visiveis.isEmpty)
                      const Padding(
                        padding: EdgeInsets.only(top: 12),
                        child: Text('Nenhum item encontrado', style: TextStyle(color: _kTextSec)),
                      ),
                    ...visiveis.map((p) {
                      final q = selected[p.id] ?? 0;
                      return ListTile(
                        dense: true,
                        title: Text(p.nome, style: const TextStyle(color: Colors.white, fontSize: 13)),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.remove, size: 18, color: Colors.white54),
                              onPressed: q > 0 ? () => setDlg(() => selected[p.id] = q - 1) : null,
                            ),
                            Text('$q', style: const TextStyle(color: Colors.white)),
                            IconButton(
                              icon: const Icon(Icons.add, size: 18, color: Colors.white54),
                              onPressed: () => setDlg(() => selected[p.id] = q + 1),
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
              ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Criar')),
            ],
          );
        },
      ),
    );

    selected.removeWhere((_, qtd) => qtd <= 0);
    if (ok != true || selected.isEmpty) return;

    final items = selected.entries.map((e) {
      final p = produtos.firstWhere((x) => x.id == e.key);
      return {'id': p.id, 'nome': p.nome, 'qtd': e.value, 'preco': p.preco};
    }).toList();

    await ref.read(grillDeliveryProvider.notifier).createOrder(
          customerName: nameCtrl.text,
          customerPhone: phoneCtrl.text,
          address: addressCtrl.text,
          items: items,
          deliveryFee: double.tryParse(feeCtrl.text.replaceAll(',', '.')) ?? 0,
        );
  }

  Widget _field(TextEditingController c, String label, {int maxLines = 1, bool isNumber = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: TextField(
        controller: c,
        maxLines: maxLines,
        keyboardType: isNumber ? const TextInputType.numberWithOptions(decimal: true) : null,
        style: const TextStyle(color: Colors.white),
        decoration: InputDecoration(labelText: label, labelStyle: const TextStyle(color: _kTextSec)),
      ),
    );
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'preparando':
        return Colors.orange;
      case 'saiu':
        return Colors.blue;
      case 'entregue':
        return Colors.green;
      default:
        return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    final ordersAsync = ref.watch(grillDeliveryProvider);
    final primary = ref.watch(appConfigProvider).primaryColor;
    final caixaAberto = ref.watch(grillCaixaIsOpenProvider);
    ref.watch(grillCaixaProvider);

    return GrillPageScaffold(
      appBar: FlowHeader(
        title: 'Delivery',
        icon: Icons.delivery_dining_outlined,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white70),
          onPressed: () => grillPopOrHome(context),
        ),
      ),
      body: Column(
        children: [
          if (!caixaAberto) const GrillCaixaClosedBanner(),
          Expanded(
            child: ordersAsync.when(
        data: (orders) {
          if (orders.isEmpty) {
            return const Center(child: Text('Nenhum pedido delivery ativo', style: TextStyle(color: _kTextSec)));
          }
          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: orders.length,
            itemBuilder: (_, i) {
              final o = orders[i];
              return Card(
                color: const Color(0xFF1F2833),
                margin: const EdgeInsets.only(bottom: 12),
                child: ListTile(
                  title: Text(o.customerName ?? 'Cliente', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(o.address ?? '', style: const TextStyle(color: _kTextSec, fontSize: 12)),
                      Text(o.customerPhone ?? '', style: const TextStyle(color: _kTextSec, fontSize: 12)),
                    ],
                  ),
                  trailing: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(_currency.format(o.total), style: TextStyle(color: primary, fontWeight: FontWeight.bold)),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: _statusColor(o.status).withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(o.status.toUpperCase(), style: TextStyle(color: _statusColor(o.status), fontSize: 10)),
                      ),
                    ],
                  ),
                  onTap: () => _showStatusMenu(o),
                ),
              );
            },
          );
        },
        loading: () => Center(child: CircularProgressIndicator(color: primary)),
        error: (e, _) => Center(child: Text('Erro: $e')),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: caixaAberto ? _novoPedido : () => showGrillCaixaFechadoSnackBar(context),
        backgroundColor: primary,
        icon: const Icon(Icons.add, color: Colors.white),
        label: const Text('Novo Pedido', style: TextStyle(color: Colors.white)),
      ),
    );
  }

  Future<void> _showStatusMenu(DeliveryOrderModel order) async {
    final config = await ref.read(grillPdvConfigProvider.future);
    final next = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: const Color(0xFF1F2833),
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(title: const Text('Preparando', style: TextStyle(color: Colors.white)), onTap: () => Navigator.pop(ctx, 'preparando')),
          ListTile(title: const Text('Saiu para entrega', style: TextStyle(color: Colors.white)), onTap: () => Navigator.pop(ctx, 'saiu')),
          ListTile(title: const Text('Entregue', style: TextStyle(color: Colors.white)), onTap: () => Navigator.pop(ctx, 'entregue')),
        ],
      ),
    );
    if (next == null) return;

    if (next == 'entregue') {
      if (!guardGrillCaixaOpen(ref, context)) return;
      // Sem forma cadastrada o diálogo não confirma, então registra como dinheiro.
      var pagamento = const PaymentSelection(name: 'Dinheiro', type: 'cash');
      if (config.paymentMethods.isNotEmpty) {
        if (!mounted) return;
        final escolha = await showDialog<PaymentSelection>(
          context: context,
          builder: (_) => GrillPaymentDialog(
            title: 'Receber pedido',
            subtitle: order.customerName ?? 'Cliente',
            subtotal: order.total,
            serviceFee: 0,
            paymentMethods: config.paymentMethods,
            allowDiscount: false,
          ),
        );
        if (escolha == null) return;
        pagamento = escolha;
      }
      await ref.read(grillDeliveryProvider.notifier).updateStatus(
            orderId: order.id,
            status: next,
            paymentMethodId: pagamento.id,
            paymentMethodName: pagamento.name,
            paymentType: pagamento.type,
          );
    } else {
      await ref.read(grillDeliveryProvider.notifier).updateStatus(orderId: order.id, status: next);
    }
  }
}
