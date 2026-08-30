import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/widgets/flow_header.dart';
import '../../../core/network/convex_client.dart';
import 'grill_theme.dart';
import 'providers/grill_menu_provider.dart';
import 'providers/grill_pdv_config_provider.dart';
import 'providers/grill_caixa_provider.dart';
import 'widgets/grill_payment_dialog.dart';
import 'widgets/grill_caixa_closed_banner.dart';
import 'widgets/grill_page_scaffold.dart';

const _kTextSec = Color(0xFFC5C6C7);

class GrillCounterSaleScreen extends ConsumerStatefulWidget {
  const GrillCounterSaleScreen({super.key});

  @override
  ConsumerState<GrillCounterSaleScreen> createState() => _GrillCounterSaleScreenState();
}

class _GrillCounterSaleScreenState extends ConsumerState<GrillCounterSaleScreen> {
  final Map<String, int> _cart = {};
  final _currency = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');
  String _search = '';

  double get _subtotal {
    final produtos = ref.read(grillMenuProvider).valueOrNull ?? [];
    double t = 0;
    for (final e in _cart.entries) {
      final p = produtos.where((x) => x.id == e.key).firstOrNull;
      if (p != null) t += p.preco * e.value;
    }
    return t;
  }

  Future<void> _finalizar() async {
    if (_cart.isEmpty) return;
    if (!guardGrillCaixaOpen(ref, context)) return;

    final config = await ref.read(grillPdvConfigProvider.future);
    final payment = await showDialog<PaymentSelection>(
      context: context,
      builder: (_) => GrillPaymentDialog(
        title: 'Venda Balcão',
        subtitle: 'Pagamento imediato',
        subtotal: _subtotal,
        serviceFee: 0,
        paymentMethods: config.paymentMethods,
      ),
    );
    if (payment == null) return;

    final produtos = ref.read(grillMenuProvider).valueOrNull ?? [];
    final items = _cart.entries.map((e) {
      final p = produtos.firstWhere((x) => x.id == e.key);
      return {'id': p.id, 'nome': p.nome, 'qtd': e.value, 'preco': p.preco, 'custo': p.custo};
    }).toList();

    final convex = ref.read(convexClientProvider);
    await convex.mutation('grill:counterSale:create', {
      'items': items,
      'paymentMethodId': payment.id,
      'paymentMethodName': payment.name,
      'paymentType': payment.type,
      'isOnCredit': payment.type == 'credit_account',
    });

    if (mounted) {
      setState(() => _cart.clear());
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Venda registrada: ${_currency.format(_subtotal)}')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final produtosAsync = ref.watch(grillMenuProvider);
    final primary = grillPrimary(context);
    final caixaAberto = ref.watch(grillCaixaIsOpenProvider);
    ref.watch(grillCaixaProvider);

    return GrillPageScaffold(
      appBar: FlowHeader(
        title: 'Balcão (F2)',
        icon: Icons.storefront_outlined,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white70),
          onPressed: () => grillPopOrHome(context),
        ),
      ),
      body: Column(
        children: [
          if (!caixaAberto) const GrillCaixaClosedBanner(),
          Expanded(
            child: produtosAsync.when(
        data: (produtos) {
          final filtered = produtos.where((p) => p.nome.toLowerCase().contains(_search.toLowerCase())).toList();
          return Row(
            children: [
              Expanded(
                flex: 2,
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: TextField(
                        style: const TextStyle(color: Colors.white),
                        decoration: InputDecoration(
                          hintText: 'Buscar produto...',
                          hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.4)),
                          prefixIcon: const Icon(Icons.search, color: _kTextSec),
                          filled: true,
                          fillColor: const Color(0xFF1F2833),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                        ),
                        onChanged: (v) => setState(() => _search = v),
                      ),
                    ),
                    Expanded(
                      child: GridView.builder(
                        padding: const EdgeInsets.all(12),
                        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: 160,
                          mainAxisExtent: 100,
                          crossAxisSpacing: 8,
                          mainAxisSpacing: 8,
                        ),
                        itemCount: filtered.length,
                        itemBuilder: (_, i) {
                          final p = filtered[i];
                          final q = _cart[p.id] ?? 0;
                          return GestureDetector(
                            onTap: () => setState(() => _cart[p.id] = q + 1),
                            child: Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: q > 0 ? primary.withValues(alpha: 0.2) : const Color(0xFF1F2833),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: q > 0 ? primary : Colors.white10),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(p.nome, maxLines: 2, overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
                                  const Spacer(),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(_currency.format(p.preco), style: TextStyle(color: primary, fontSize: 11)),
                                      if (q > 0) Text('x$q', style: const TextStyle(color: Colors.white70, fontSize: 11)),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                width: 300,
                decoration: BoxDecoration(
                  color: const Color(0xCC09090B),
                  border: Border(left: BorderSide(color: Colors.white.withValues(alpha: 0.1))),
                ),
                child: Column(
                  children: [
                    const Padding(
                      padding: EdgeInsets.all(16),
                      child: Text('CARRINHO', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, letterSpacing: 2)),
                    ),
                    Expanded(
                      child: ListView(
                        children: _cart.entries.map((e) {
                          final p = produtos.firstWhere((x) => x.id == e.key);
                          return ListTile(
                            title: Text('${e.value}x ${p.nome}', style: const TextStyle(color: Colors.white, fontSize: 13)),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(_currency.format(p.preco * e.value), style: TextStyle(color: primary)),
                                IconButton(
                                  icon: const Icon(Icons.remove_circle_outline, color: _kTextSec, size: 18),
                                  onPressed: () => setState(() {
                                    if (e.value <= 1) {
                                      _cart.remove(e.key);
                                    } else {
                                      _cart[e.key] = e.value - 1;
                                    }
                                  }),
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text('TOTAL: ${_currency.format(_subtotal)}',
                              style: TextStyle(color: primary, fontSize: 24, fontWeight: FontWeight.w900)),
                          const SizedBox(height: 12),
                          ElevatedButton(
                            onPressed: (_cart.isEmpty || !caixaAberto) ? null : _finalizar,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: primary,
                              padding: const EdgeInsets.symmetric(vertical: 16),
                            ),
                            child: const Text('Finalizar Venda', style: TextStyle(fontWeight: FontWeight.bold)),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
        loading: () => Center(child: CircularProgressIndicator(color: primary)),
        error: (e, _) => Center(child: Text('Erro: $e')),
            ),
          ),
        ],
      ),
    );
  }
}
