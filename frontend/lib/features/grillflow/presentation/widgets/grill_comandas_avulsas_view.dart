import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/config/app_config.dart';
import '../../core/grill_print_service.dart';
import '../grill_theme.dart';
import '../providers/grill_comandas_provider.dart';
import '../providers/grill_menu_provider.dart';
import '../providers/grill_pdv_config_provider.dart';
import '../providers/grill_caixa_provider.dart';
import 'grill_payment_dialog.dart';
import 'grill_caixa_closed_banner.dart';

const _kTextSec = Color(0xFFC5C6C7);

/// Conteúdo de comandas avulsas — embutido na tela de Mesas.
class GrillComandasAvulsasView extends ConsumerStatefulWidget {
  const GrillComandasAvulsasView({super.key});

  @override
  ConsumerState<GrillComandasAvulsasView> createState() => _GrillComandasAvulsasViewState();
}

class _GrillComandasAvulsasViewState extends ConsumerState<GrillComandasAvulsasView> {
  final _currency = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');
  String? _selectedId;

  Future<void> _novaComanda() async {
    if (!guardGrillCaixaOpen(ref, context)) return;

    final tables = await ref.read(grillComandasProvider.notifier).tableNumbers();
    if (!mounted) return;
    final nameCtrl = TextEditingController();
    int? tableNumber;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1F2833),
        title: const Text('Nova comanda', style: TextStyle(color: Colors.white)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(
                labelText: 'Nome do cliente (opcional)',
                labelStyle: TextStyle(color: _kTextSec),
              ),
            ),
            DropdownButtonFormField<int?>(
              dropdownColor: const Color(0xFF1F2833),
              style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(
                labelText: 'Mesa (opcional)',
                labelStyle: TextStyle(color: _kTextSec),
              ),
              items: [
                const DropdownMenuItem<int?>(value: null, child: Text('Sem mesa')),
                for (final n in tables) DropdownMenuItem<int?>(value: n, child: Text('Mesa $n')),
              ],
              onChanged: (value) => tableNumber = value,
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Abrir comanda')),
        ],
      ),
    );
    if (ok == true && mounted) {
      final comanda = await ref.read(grillComandasProvider.notifier).openComanda(
            customerName: nameCtrl.text.trim().isEmpty ? null : nameCtrl.text.trim(),
            tableNumber: tableNumber,
          );
      setState(() => _selectedId = comanda.id);
    }
  }

  Future<void> _addItems(ComandaModel comanda) async {
    if (!guardGrillCaixaOpen(ref, context)) return;

    final produtos = (ref.read(grillMenuProvider).valueOrNull ?? [])
        .where((p) => p.aVenda)
        .toList();
    if (produtos.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Cadastre itens no cardápio primeiro.')),
      );
      return;
    }
    final selected = await showModalBottomSheet<Map<String, int>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1F2833),
      builder: (ctx) => _ProductPickerSheet(produtos: produtos),
    );
    if (selected == null || selected.isEmpty) return;

    final items = selected.entries.where((e) => e.value > 0).map((e) {
      final p = produtos.firstWhere((x) => x.id == e.key);
      return {'id': p.id, 'nome': p.nome, 'qtd': e.value, 'preco': p.preco, 'custo': p.custo};
    }).toList();

    if (items.isEmpty) return;
    await ref.read(grillComandasProvider.notifier).addItems(comanda.id, items);
  }

  /// PDF de conferência com número, nome, mesa e o que já foi enviado.
  Future<void> _imprimir(ComandaModel comanda) async {
    final orders = await ref.read(grillComandasProvider.notifier).getOrders(comanda.id);
    await GrillPrintService.shareBillPdf(BillData(
      title: 'Conferência de Conta',
      subtitle: comanda.title,
      items: [
        for (final item in _sentItems(orders))
          BillItem(
            name: '${item['nome'] ?? 'Item'}',
            qty: _qtyOf(item),
            unitPrice: (item['preco'] as num?)?.toDouble() ?? 0,
            observation: item['observacao'] as String?,
          ),
      ],
      subtotal: comanda.currentTotal,
      total: comanda.currentTotal,
    ));
  }

  Future<void> _fecharComanda(ComandaModel comanda) async {
    if (!guardGrillCaixaOpen(ref, context)) return;

    final config = await ref.read(grillPdvConfigProvider.future);
    final feeEnabled = config.serviceFeeEnabled;
    final feePct = config.serviceFeePercent;
    final serviceFee = feeEnabled ? comanda.currentTotal * (feePct / 100) : 0.0;

    final payment = await showDialog<PaymentSelection>(
      context: context,
      builder: (_) => GrillPaymentDialog(
        title: 'Fechar conta',
        subtitle: comanda.title,
        subtotal: comanda.currentTotal,
        serviceFee: serviceFee,
        paymentMethods: config.paymentMethods,
      ),
    );
    if (payment == null) return;

    await ref.read(grillComandasProvider.notifier).closeComanda(
          comandaId: comanda.id,
          paymentMethodId: payment.id,
          paymentMethodName: payment.name,
          paymentType: payment.type,
          serviceFee: serviceFee,
          discount: payment.discount,
          isOnCredit: payment.type == 'credit_account',
        );
    if (mounted) {
      setState(() => _selectedId = null);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Comanda fechada com sucesso!')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final comandasAsync = ref.watch(grillComandasProvider);
    final primary = ref.watch(appConfigProvider).primaryColor;
    final caixaAberto = ref.watch(grillCaixaIsOpenProvider);
    ref.watch(grillCaixaProvider);

    return Stack(
      children: [
        Column(
          children: [
            if (!caixaAberto) const GrillCaixaClosedBanner(compact: true),
            Expanded(
              child: comandasAsync.when(
          data: (comandas) {
            if (comandas.isEmpty) {
              return Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.receipt_long_outlined, size: 64, color: Colors.white.withValues(alpha: 0.4)),
                    const SizedBox(height: 16),
                    Text(
                      'Nenhuma comanda aberta',
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.7)),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Toque em "Nova Comanda" para abrir uma.',
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.45), fontSize: 13),
                    ),
                  ],
                ),
              );
            }
            return LayoutBuilder(
              builder: (context, constraints) {
                final isMobile = constraints.maxWidth < 720;
                if (isMobile) {
                  if (_selectedId == null) {
                    return ListView.builder(
                      padding: const EdgeInsets.fromLTRB(12, 12, 12, 88),
                      itemCount: comandas.length,
                      itemBuilder: (_, i) {
                        final c = comandas[i];
                        return Card(
                          color: const Color(0xFF1F2833),
                          margin: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            title: Text(c.title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                            trailing: Text(_currency.format(c.currentTotal), style: TextStyle(color: primary)),
                            onTap: () => setState(() => _selectedId = c.id),
                          ),
                        );
                      },
                    );
                  }
                  final comanda = comandas.firstWhere((c) => c.id == _selectedId);
                  return Column(
                    children: [
                      Align(
                        alignment: Alignment.centerLeft,
                        child: IconButton(
                          icon: const Icon(Icons.arrow_back, color: Colors.white70),
                          onPressed: () => setState(() => _selectedId = null),
                        ),
                      ),
                      Expanded(
                        child: _ComandaDetail(
                          comanda: comanda,
                          onAddItems: _addItems,
                          onClose: _fecharComanda,
                          onPrint: _imprimir,
                        ),
                      ),
                    ],
                  );
                }

                return Row(
                  children: [
                    SizedBox(
                      width: 280,
                      child: ListView.builder(
                        padding: const EdgeInsets.all(12),
                        itemCount: comandas.length,
                        itemBuilder: (_, i) {
                          final c = comandas[i];
                          final selected = c.id == _selectedId;
                          return Card(
                            color: selected ? primary.withValues(alpha: 0.2) : const Color(0xFF1F2833),
                            child: ListTile(
                              title: Text(c.title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                              trailing: Text(_currency.format(c.currentTotal), style: TextStyle(color: primary)),
                              onTap: () => setState(() => _selectedId = c.id),
                            ),
                          );
                        },
                      ),
                    ),
                    Expanded(
                      child: _selectedId == null
                          ? const Center(child: Text('Selecione uma comanda', style: TextStyle(color: _kTextSec)))
                          : _ComandaDetail(
                              comanda: comandas.firstWhere((c) => c.id == _selectedId),
                              onAddItems: _addItems,
                              onClose: _fecharComanda,
                              onPrint: _imprimir,
                            ),
                    ),
                  ],
                );
              },
            );
          },
          loading: () => Center(child: CircularProgressIndicator(color: primary)),
          error: (e, _) => Center(child: Text('Erro: $e', style: const TextStyle(color: Colors.red))),
              ),
            ),
          ],
        ),
        Positioned(
          right: 16,
          bottom: 16,
          child: FloatingActionButton.extended(
            onPressed: caixaAberto ? _novaComanda : () => showGrillCaixaFechadoSnackBar(context),
            backgroundColor: primary,
            icon: const Icon(Icons.add, color: Colors.white),
            label: const Text('Nova Comanda', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ),
      ],
    );
  }
}

class _ComandaDetail extends StatelessWidget {
  final ComandaModel comanda;
  final void Function(ComandaModel) onAddItems;
  final void Function(ComandaModel) onClose;
  final void Function(ComandaModel) onPrint;

  const _ComandaDetail({
    required this.comanda,
    required this.onAddItems,
    required this.onClose,
    required this.onPrint,
  });

  @override
  Widget build(BuildContext context) {
    final currency = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            comanda.title,
            style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),
          Text(
            'Total: ${currency.format(comanda.currentTotal)}',
            style: TextStyle(color: grillPrimary(context), fontSize: 28, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 16),
          const Text('Itens já enviados para a cozinha', style: TextStyle(color: _kTextSec)),
          Expanded(child: _SentItems(comanda: comanda)),
          Row(
            children: [
              OutlinedButton.icon(
                onPressed: () => onPrint(comanda),
                icon: const Icon(Icons.print_outlined),
                label: const Text('PDF'),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () => onAddItems(comanda),
                  icon: const Icon(Icons.add),
                  label: const Text('Lançar Itens'),
                  style: ElevatedButton.styleFrom(backgroundColor: grillPrimary(context)),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () => onClose(comanda),
                  icon: const Icon(Icons.payment),
                  label: const Text('Fechar / Pagar'),
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

int _qtyOf(Map<String, dynamic> item) => (item['qtd'] as num? ?? item['quantidade'] as num?)?.toInt() ?? 1;

/// Junta os itens de todas as rodadas (o servidor pode devolver `items` como texto ou lista).
List<Map<String, dynamic>> _sentItems(List<Map<String, dynamic>> orders) => [
      for (final order in orders)
        for (final item in (order['items'] as List<dynamic>? ?? const []))
          Map<String, dynamic>.from(item as Map),
    ];

class _SentItems extends ConsumerWidget {
  final ComandaModel comanda;
  const _SentItems({required this.comanda});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: ref.read(grillComandasProvider.notifier).getOrders(comanda.id),
      builder: (context, snapshot) {
        final items = _sentItems(snapshot.data ?? const []);
        if (items.isEmpty) {
          return const Align(
            alignment: Alignment.topLeft,
            child: Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text('Nada enviado ainda', style: TextStyle(color: Colors.white38)),
            ),
          );
        }
        return ListView(
          children: [
            for (final item in items)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Text('${_qtyOf(item)}× ${item['nome'] ?? 'Item'}', style: const TextStyle(color: Colors.white)),
              ),
          ],
        );
      },
    );
  }
}

class _ProductPickerSheet extends StatefulWidget {
  final List<Produto> produtos;
  const _ProductPickerSheet({required this.produtos});

  @override
  State<_ProductPickerSheet> createState() => _ProductPickerSheetState();
}

class _ProductPickerSheetState extends State<_ProductPickerSheet> {
  final Map<String, int> _qty = {};

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.7,
      builder: (_, scroll) => Column(
        children: [
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              'Selecionar produtos',
              style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
            ),
          ),
          Expanded(
            child: ListView.builder(
              controller: scroll,
              itemCount: widget.produtos.length,
              itemBuilder: (_, i) {
                final p = widget.produtos[i];
                final q = _qty[p.id] ?? 0;
                return ListTile(
                  title: Text(p.nome, style: const TextStyle(color: Colors.white)),
                  subtitle: Text('R\$ ${p.preco.toStringAsFixed(2)}', style: const TextStyle(color: _kTextSec)),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.remove, color: Colors.white),
                        onPressed: q > 0 ? () => setState(() => _qty[p.id] = q - 1) : null,
                      ),
                      Text('$q', style: const TextStyle(color: Colors.white)),
                      IconButton(
                        icon: const Icon(Icons.add, color: Colors.white),
                        onPressed: () => setState(() => _qty[p.id] = q + 1),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: ElevatedButton(
              onPressed: () => Navigator.pop(context, _qty),
              child: const Text('Enviar para a cozinha'),
            ),
          ),
        ],
      ),
    );
  }
}
