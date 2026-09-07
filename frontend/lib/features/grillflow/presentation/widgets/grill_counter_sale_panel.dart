import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/network/convex_client.dart';
import '../../core/offline/grill_device_id.dart';
import '../../core/offline/grill_offline_providers.dart';
import '../../core/offline/grill_sync_engine.dart';
import '../providers/grill_pdv_provider.dart';
import '../grill_theme.dart';
import '../providers/grill_menu_provider.dart';
import '../providers/grill_pdv_config_provider.dart';
import '../providers/grill_caixa_provider.dart';
import 'grill_payment_dialog.dart';
import 'grill_caixa_closed_banner.dart';
import 'grill_product_image.dart';

class GrillCounterSalePanel extends ConsumerStatefulWidget {
  const GrillCounterSalePanel({super.key});

  @override
  ConsumerState<GrillCounterSalePanel> createState() => _GrillCounterSalePanelState();
}

class _GrillCounterSalePanelState extends ConsumerState<GrillCounterSalePanel> {
  final Map<String, int> _cart = {};
  final _currency = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');
  String _search = '';

  int get _itemCount => _cart.values.fold(0, (a, b) => a + b);

  double get _subtotal {
    final produtos = ref.read(grillMenuProvider).valueOrNull ?? [];
    double total = 0;
    for (final entry in _cart.entries) {
      final produto = produtos.where((p) => p.id == entry.key).firstOrNull;
      if (produto != null) total += produto.preco * entry.value;
    }
    return total;
  }

  Future<void> _finalizar() async {
    if (_cart.isEmpty) return;
    if (!guardGrillCaixaOpen(ref, context)) return;

    final config = await ref.read(grillPdvConfigProvider.future);
    if (!mounted) return;

    final payment = await showDialog<PaymentSelection>(
      context: context,
      builder: (_) => GrillPaymentDialog(
        title: 'Venda no Balcão',
        subtitle: 'Pagamento imediato',
        subtotal: _subtotal,
        serviceFee: 0,
        paymentMethods: config.paymentMethods,
      ),
    );
    if (payment == null) return;

    final produtos = ref.read(grillMenuProvider).valueOrNull ?? [];
    final items = _cart.entries.map((entry) {
      final produto = produtos.firstWhere((p) => p.id == entry.key);
      return {
        'id': produto.id,
        'nome': produto.nome,
        'qtd': entry.value,
        'preco': produto.preco,
        'custo': produto.custo,
      };
    }).toList();

    final orgSlug = await ref.read(grillOrgSlugProvider.future);
    if (orgSlug != null) {
      final db = await ref.read(grillLocalDatabaseProvider.future);
      final deviceId = await ref.read(grillDeviceIdProvider.future);
      final syncEngine = await ref.read(grillSyncEngineProvider.future);
      final repo = GrillOfflineRepository(
        db: db,
        deviceId: deviceId,
        orgSlug: orgSlug,
        syncEngine: syncEngine,
      );
      await repo.enqueue('grill:counterSale:create', {
        'items': items,
        'paymentMethodId': payment.id,
        'paymentMethodName': payment.name,
        'paymentType': payment.type,
        'discount': payment.discount,
        'isOnCredit': payment.type == 'credit_account',
      });
    } else {
      final convex = ref.read(convexClientProvider);
      await convex.mutation('grill:counterSale:create', {
        'items': items,
        'paymentMethodId': payment.id,
        'paymentMethodName': payment.name,
        'paymentType': payment.type,
        'discount': payment.discount,
        'isOnCredit': payment.type == 'credit_account',
      });
    }

    ref.invalidate(grillCaixaProvider);

    if (mounted) {
      setState(() => _cart.clear());
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Venda registrada: ${_currency.format(_subtotal)}'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final produtosAsync = ref.watch(grillMenuProvider);
    final primary = grillPrimary(context);
    final secondary = grillSecondary(context);
    final caixaAberto = ref.watch(grillCaixaIsOpenProvider);
    final isWide = MediaQuery.sizeOf(context).width >= 760;

    return Column(
      children: [
        if (!caixaAberto) const GrillCaixaClosedBanner(compact: true),
        Expanded(
          child: produtosAsync.when(
            loading: () => Center(child: CircularProgressIndicator(color: primary)),
            error: (error, _) => Center(child: Text('Erro: $error', style: const TextStyle(color: Colors.white70))),
            data: (produtos) {
              final filtered = produtos
                  .where((p) => p.ativo)
                  .where((p) => p.nome.toLowerCase().contains(_search.toLowerCase()))
                  .toList();

              if (isWide) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(flex: 3, child: _buildCatalog(filtered, primary, secondary, caixaAberto)),
                    _buildCartPanel(produtos, primary, secondary, caixaAberto, width: 320),
                  ],
                );
              }

              return Column(
                children: [
                  Expanded(child: _buildCatalog(filtered, primary, secondary, caixaAberto)),
                  _buildCartPanel(produtos, primary, secondary, caixaAberto),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildCatalog(List<Produto> produtos, Color primary, Color secondary, bool caixaAberto) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
              child: TextField(
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  hintText: 'Buscar no cardápio...',
                  hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.35)),
                  prefixIcon: Icon(Icons.search_rounded, color: primary.withValues(alpha: 0.9)),
                  filled: true,
                  fillColor: const Color(0xFF09090B).withValues(alpha: 0.75),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(color: primary.withValues(alpha: 0.6), width: 1.5),
                  ),
                ),
                onChanged: (value) => setState(() => _search = value),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Icon(Icons.grid_view_rounded, size: 14, color: primary.withValues(alpha: 0.8)),
              const SizedBox(width: 6),
              Text(
                '${produtos.length} itens',
                style: TextStyle(color: Colors.white.withValues(alpha: 0.45), fontSize: 12, fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: produtos.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.restaurant_menu_outlined, size: 48, color: Colors.white.withValues(alpha: 0.15)),
                      const SizedBox(height: 12),
                      Text(
                        _search.isEmpty ? 'Nenhum item no cardápio' : 'Nada encontrado para "$_search"',
                        style: TextStyle(color: Colors.white.withValues(alpha: 0.5)),
                      ),
                    ],
                  ),
                )
              : GridView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 148,
                    mainAxisExtent: 168,
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                  ),
                  itemCount: produtos.length,
                  itemBuilder: (_, index) => _ProductTile(
                    produto: produtos[index],
                    qty: _cart[produtos[index].id] ?? 0,
                    primary: primary,
                    secondary: secondary,
                    currency: _currency,
                    enabled: caixaAberto,
                    onTap: () => setState(() {
                      final id = produtos[index].id;
                      _cart[id] = (_cart[id] ?? 0) + 1;
                    }),
                  ),
                ),
        ),
      ],
    );
  }

  Widget _buildCartPanel(
    List<Produto> produtos,
    Color primary,
    Color secondary,
    bool caixaAberto, {
    double? width,
  }) {
    return ClipRRect(
      borderRadius: width == null
          ? const BorderRadius.vertical(top: Radius.circular(24))
          : BorderRadius.zero,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          width: width,
          decoration: BoxDecoration(
            color: const Color(0xFF09090B).withValues(alpha: 0.88),
            border: Border(
              top: width == null ? BorderSide(color: primary.withValues(alpha: 0.25), width: 1.5) : BorderSide.none,
              left: width != null ? BorderSide(color: Colors.white.withValues(alpha: 0.08)) : BorderSide.none,
            ),
            boxShadow: width == null
                ? [BoxShadow(color: primary.withValues(alpha: 0.08), blurRadius: 24, offset: const Offset(0, -4))]
                : null,
          ),
          child: Column(
            mainAxisSize: width == null ? MainAxisSize.min : MainAxisSize.max,
            children: [
              Container(
                height: 3,
                decoration: BoxDecoration(
                  gradient: LinearGradient(colors: [primary, secondary]),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(colors: [primary.withValues(alpha: 0.25), secondary.withValues(alpha: 0.15)]),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(Icons.shopping_bag_outlined, color: primary, size: 20),
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text(
                        'Comanda rápida',
                        style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                      ),
                    ),
                    if (_itemCount > 0)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: primary.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: primary.withValues(alpha: 0.35)),
                        ),
                        child: Text(
                          '$_itemCount',
                          style: TextStyle(color: primary, fontWeight: FontWeight.w800, fontSize: 13),
                        ),
                      ),
                  ],
                ),
              ),
              if (width != null)
                Expanded(child: _cartList(produtos, primary))
              else
                ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: _cart.isEmpty ? 80 : 200),
                  child: _cartList(produtos, primary),
                ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        const Text('Total', style: TextStyle(color: Colors.white54, fontSize: 13)),
                        const Spacer(),
                        Text(
                          _currency.format(_subtotal),
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 28,
                            fontWeight: FontWeight.w900,
                            shadows: [Shadow(color: primary.withValues(alpha: 0.4), blurRadius: 12)],
                          ),
                        ),
                      ],
                    ),
                    if (_cart.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      TextButton.icon(
                        onPressed: () => setState(_cart.clear),
                        icon: const Icon(Icons.delete_outline, size: 16),
                        label: const Text('Limpar comanda'),
                        style: TextButton.styleFrom(foregroundColor: Colors.white38),
                      ),
                    ],
                    const SizedBox(height: 8),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(colors: [primary, secondary]),
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [
                          BoxShadow(color: primary.withValues(alpha: 0.35), blurRadius: 16, offset: const Offset(0, 6)),
                        ],
                      ),
                      child: ElevatedButton(
                        onPressed: (_cart.isEmpty || !caixaAberto) ? null : _finalizar,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.transparent,
                          shadowColor: Colors.transparent,
                          disabledBackgroundColor: Colors.transparent,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        ),
                        child: const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.payments_outlined, color: Colors.white),
                            SizedBox(width: 8),
                            Text('Cobrar agora', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _cartList(List<Produto> produtos, Color primary) {
    if (_cart.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'Toque nos produtos para montar a venda',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white.withValues(alpha: 0.35), fontSize: 13, height: 1.4),
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(12, 12, 8, 0),
      itemCount: _cart.length,
      separatorBuilder: (_, __) => Divider(color: Colors.white.withValues(alpha: 0.06), height: 1),
      itemBuilder: (_, index) {
        final entry = _cart.entries.elementAt(index);
        final produto = produtos.firstWhere((p) => p.id == entry.key);
        return Row(
          children: [
            Container(
              width: 28,
              height: 28,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: primary.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text('${entry.value}', style: TextStyle(color: primary, fontWeight: FontWeight.bold, fontSize: 12)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                produto.nome,
                style: const TextStyle(color: Colors.white, fontSize: 13),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Text(_currency.format(produto.preco * entry.value), style: TextStyle(color: primary, fontWeight: FontWeight.w600, fontSize: 13)),
            IconButton(
              icon: Icon(Icons.remove_circle_outline, color: Colors.white.withValues(alpha: 0.35), size: 20),
              onPressed: () => setState(() {
                if (entry.value <= 1) {
                  _cart.remove(entry.key);
                } else {
                  _cart[entry.key] = entry.value - 1;
                }
              }),
            ),
          ],
        );
      },
    );
  }
}

class _ProductTile extends StatelessWidget {
  final Produto produto;
  final int qty;
  final Color primary;
  final Color secondary;
  final NumberFormat currency;
  final bool enabled;
  final VoidCallback onTap;

  const _ProductTile({
    required this.produto,
    required this.qty,
    required this.primary,
    required this.secondary,
    required this.currency,
    required this.enabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final selected = qty > 0;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(18),
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: selected ? primary.withValues(alpha: 0.7) : Colors.white.withValues(alpha: 0.08),
              width: selected ? 1.5 : 1,
            ),
            gradient: selected
                ? LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [primary.withValues(alpha: 0.18), secondary.withValues(alpha: 0.08)],
                  )
                : null,
            color: selected ? null : const Color(0xFF0D0D12).withValues(alpha: 0.85),
            boxShadow: selected ? [BoxShadow(color: primary.withValues(alpha: 0.15), blurRadius: 12, offset: const Offset(0, 4))] : null,
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(17),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      GrillProductImage(imageUrl: produto.imageUrl),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Colors.transparent, Colors.black.withValues(alpha: 0.75)],
                          ),
                        ),
                      ),
                      if (qty > 0)
                        Positioned(
                          top: 6,
                          right: 6,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(colors: [primary, secondary]),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text('×$qty', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
                          ),
                        ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        produto.nome,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600, height: 1.2),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        currency.format(produto.preco),
                        style: TextStyle(color: primary, fontSize: 12, fontWeight: FontWeight.w800),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
