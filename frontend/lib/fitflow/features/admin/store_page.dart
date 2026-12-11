import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/widgets/flow_app_bar_title.dart';
import '../../core/auth/auth_provider.dart';
import '../../core/theme/org_brand_colors.dart';
import '../../core/widgets/animated_background.dart';
import 'assisted_sale_bottom_sheet.dart';

enum _StoreSection { orders, stock }

class StorePage extends ConsumerStatefulWidget {
  const StorePage({super.key});

  @override
  ConsumerState<StorePage> createState() => _StorePageState();
}

class _StorePageState extends ConsumerState<StorePage>
    with TickerProviderStateMixin {
  bool _isLoading = true;
  String? _error;
  List<dynamic> _orders = [];
  List<dynamic> _products = [];
  String? _subdomain;
  String? _customDomain;
  _StoreSection _section = _StoreSection.orders;

  late final AnimationController _enterController;
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _enterController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      if (_tabController.indexIsChanging) return;
      setState(() {
        _section = _tabController.index == 0
            ? _StoreSection.orders
            : _StoreSection.stock;
      });
      _enterController.forward(from: 0);
    });
    _loadData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _enterController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;
      if (token == null) throw Exception('Token não encontrado.');

      if (_subdomain == null && _customDomain == null) {
        try {
          final ctRes = await client.query('cts:getMyCT', {'token': token});
          if (ctRes != null) {
            _subdomain = ctRes['subdomain']?.toString();
            _customDomain = ctRes['customDomain']?.toString();
          }
        } catch (_) {}
      }

      final results = await Future.wait([
        client.query('store:listAdminOrders', {'token': token}),
        client.query('store:listAdminProducts', {'token': token}),
      ]);

      if (!mounted) return;
      setState(() {
        _orders = (results[0] as List?) ?? [];
        _products = (results[1] as List?) ?? [];
        _isLoading = false;
      });
      _enterController.forward(from: 0);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceAll('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  int get _pendingOrders => _orders
      .where((o) => (o['status'] ?? '') == 'pending_payment')
      .length;

  int get _paidOrders =>
      _orders.where((o) => (o['status'] ?? '') == 'paid').length;

  double get _paidRevenue {
    var sum = 0.0;
    for (final o in _orders) {
      if ((o['status'] ?? '') != 'paid') continue;
      sum += ((o['totalAmountCents'] as num?) ?? 0) / 100.0;
    }
    return sum;
  }

  int get _lowStock => _products.where((p) {
        final stock = (p['stockQty'] as num?)?.toInt() ?? 0;
        return stock > 0 && stock <= 3;
      }).length;

  int get _outOfStock => _products
      .where((p) => ((p['stockQty'] as num?)?.toInt() ?? 0) <= 0)
      .length;

  String _productUrl(String productId) {
    final domain = _customDomain?.trim();
    if (domain != null && domain.isNotEmpty) {
      final clean = domain.replaceAll(RegExp(r'^https?://'), '');
      return 'https://$clean/loja/produto/$productId';
    }
    final sub = _subdomain?.trim();
    if (sub != null && sub.isNotEmpty) {
      return 'https://$sub.fightflowtm.com.br/loja/produto/$productId';
    }
    return 'https://fightflowtm.com.br/loja/produto/$productId';
  }

  Future<void> _shareProduct(Map<String, dynamic> product) async {
    final id = product['_id']?.toString() ?? '';
    final name = product['name']?.toString() ?? 'Produto';
    try {
      await SharePlus.instance.share(
        ShareParams(text: 'Confira "$name" na nossa lojinha: ${_productUrl(id)}'),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erro ao compartilhar: $e')),
      );
    }
  }

  Future<void> _openOrder(String orderId) async {
    await context.push('/admin/academia/loja/pedido/detalhe', extra: orderId);
    _loadData();
  }

  Future<void> _openProductForm([Map<String, dynamic>? product]) async {
    final result =
        await context.push<bool>('/admin/academia/loja/formulario', extra: product);
    if (result == true) _loadData();
  }

  Future<void> _openAssistedSale() async {
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const AssistedSaleBottomSheet(),
    );
    _loadData();
  }

  @override
  Widget build(BuildContext context) {
    final brand = OrgBrandColors.fromRef(ref);
    final primary = brand.primary;
    final secondary = brand.secondary;
    final onPrimary = brand.onPrimary;

    return Scaffold(
      backgroundColor: const Color(0xFF050507),
      extendBodyBehindAppBar: true,
      floatingActionButton: !_isLoading && _section == _StoreSection.orders
          ? FloatingActionButton.extended(
              onPressed: _openAssistedSale,
              backgroundColor: primary,
              foregroundColor: onPrimary,
              icon: const Icon(Icons.point_of_sale_rounded),
              label: Text(
                'Venda assistida',
                style: GoogleFonts.outfit(fontWeight: FontWeight.w800),
              ),
            )
          : null,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
          onPressed: () => context.pop(),
        ),
        title: FlowAppBarTitle(
          title: 'Lojinha do CT',
          icon: Icons.storefront_rounded,
          gradientColors: [primary, secondary],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded, color: Colors.white70),
            tooltip: 'Atualizar',
            onPressed: _loadData,
          ),
          IconButton(
            onPressed: _isLoading ? null : () => _openProductForm(),
            tooltip: 'Novo produto',
            icon: Icon(Icons.add_rounded, color: primary),
          ),
        ],
        flexibleSpace: ClipRect(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
            child: Container(
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.25),
                border: Border(
                  bottom: BorderSide(color: primary.withValues(alpha: 0.18)),
                ),
              ),
            ),
          ),
        ),
      ),
      body: AnimatedBackground(
        child: Stack(
          children: [
            Positioned(
              top: -80,
              right: -60,
              child: IgnorePointer(
                child: Container(
                  width: 280,
                  height: 280,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        primary.withValues(alpha: 0.28),
                        primary.withValues(alpha: 0.0),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              bottom: 40,
              left: -80,
              child: IgnorePointer(
                child: Container(
                  width: 260,
                  height: 260,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        secondary.withValues(alpha: 0.18),
                        secondary.withValues(alpha: 0.0),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            SafeArea(
              child: _isLoading
                  ? Center(
                      child: CircularProgressIndicator(
                        valueColor: AlwaysStoppedAnimation<Color>(primary),
                      ),
                    )
                  : _error != null
                      ? _buildError(primary)
                      : RefreshIndicator(
                          onRefresh: _loadData,
                          color: primary,
                          backgroundColor: const Color(0xFF16161C),
                          child: CustomScrollView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            slivers: [
                              SliverToBoxAdapter(
                                child: Padding(
                                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.stretch,
                                    children: [
                                      _buildHero(primary, secondary, onPrimary),
                                      const SizedBox(height: 16),
                                      _buildKpis(primary, secondary),
                                      const SizedBox(height: 18),
                                      _buildSectionSwitcher(primary, onPrimary),
                                      const SizedBox(height: 14),
                                    ],
                                  ),
                                ),
                              ),
                              if (_section == _StoreSection.orders)
                                ..._buildOrdersSlivers(primary)
                              else
                                ..._buildStockSlivers(primary),
                              const SliverToBoxAdapter(
                                child: SizedBox(height: 110),
                              ),
                            ],
                          ),
                        ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildError(Color primary) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off_rounded, color: Colors.redAccent, size: 48),
            const SizedBox(height: 12),
            Text(
              _error!,
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(color: Colors.white70),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _loadData,
              style: ElevatedButton.styleFrom(
                backgroundColor: primary,
                foregroundColor: Colors.black,
              ),
              child: const Text('Tentar novamente'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHero(Color primary, Color secondary, Color onPrimary) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: SizedBox(
        height: 168,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(
              'assets/capas/Loja.png',
              fit: BoxFit.cover,
              errorBuilder: (_, error, stackTrace) => Container(color: const Color(0xFF121218)),
            ),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    primary.withValues(alpha: 0.55),
                    Colors.black.withValues(alpha: 0.82),
                    secondary.withValues(alpha: 0.35),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
                    ),
                    child: Text(
                      'OPERAÇÃO DA LOJA',
                      style: GoogleFonts.outfit(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.6,
                      ),
                    ),
                  ),
                  const Spacer(),
                  Text(
                    'Pedidos e estoque\nno mesmo pulso.',
                    style: GoogleFonts.outfit(
                      color: Colors.white,
                      fontSize: 26,
                      height: 1.05,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -0.6,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${_orders.length} pedidos · ${_products.length} produtos',
                    style: GoogleFonts.inter(
                      color: Colors.white.withValues(alpha: 0.75),
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            Positioned(
              right: 16,
              bottom: 16,
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: primary,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: primary.withValues(alpha: 0.45),
                      blurRadius: 18,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Icon(Icons.local_mall_rounded, color: onPrimary, size: 22),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildKpis(Color primary, Color secondary) {
    return SizedBox(
      height: 92,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          _kpiTile(
            label: 'Pendentes',
            value: '$_pendingOrders',
            icon: Icons.hourglass_top_rounded,
            accent: const Color(0xFFFF9100),
            width: 128,
          ),
          _kpiTile(
            label: 'Pagos',
            value: '$_paidOrders',
            icon: Icons.verified_rounded,
            accent: const Color(0xFF00E676),
            width: 110,
          ),
          _kpiTile(
            label: 'Receita loja',
            value: 'R\$ ${_paidRevenue.toStringAsFixed(0)}',
            icon: Icons.payments_rounded,
            accent: primary,
            width: 148,
          ),
          _kpiTile(
            label: 'Estoque baixo',
            value: '$_lowStock',
            icon: Icons.warning_amber_rounded,
            accent: secondary,
            width: 132,
          ),
          _kpiTile(
            label: 'Esgotados',
            value: '$_outOfStock',
            icon: Icons.remove_shopping_cart_rounded,
            accent: Colors.redAccent,
            width: 120,
          ),
        ],
      ),
    );
  }

  Widget _kpiTile({
    required String label,
    required String value,
    required IconData icon,
    required Color accent,
    required double width,
  }) {
    return Container(
      width: width,
      margin: const EdgeInsets.only(right: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        color: Colors.white.withValues(alpha: 0.03),
        border: Border.all(color: accent.withValues(alpha: 0.28)),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            accent.withValues(alpha: 0.14),
            Colors.white.withValues(alpha: 0.02),
          ],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: accent, size: 16),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.outfit(
                    color: Colors.white54,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const Spacer(),
          Text(
            value,
            style: GoogleFonts.outfit(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.w900,
              letterSpacing: -0.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionSwitcher(Color primary, Color onPrimary) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: TabBar(
        controller: _tabController,
        indicatorSize: TabBarIndicatorSize.tab,
        dividerColor: Colors.transparent,
        indicator: BoxDecoration(
          color: primary,
          borderRadius: BorderRadius.circular(14),
          boxShadow: [
            BoxShadow(
              color: primary.withValues(alpha: 0.35),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        labelColor: onPrimary,
        unselectedLabelColor: Colors.white60,
        labelStyle: GoogleFonts.outfit(fontWeight: FontWeight.w800, fontSize: 13),
        unselectedLabelStyle:
            GoogleFonts.outfit(fontWeight: FontWeight.w600, fontSize: 13),
        tabs: [
          Tab(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.receipt_long_rounded, size: 16),
                const SizedBox(width: 6),
                Text('Pedidos (${_orders.length})'),
              ],
            ),
          ),
          Tab(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.inventory_2_rounded, size: 16),
                const SizedBox(width: 6),
                Text('Estoque (${_products.length})'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildOrdersSlivers(Color primary) {
    if (_orders.isEmpty) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: _emptyState(
            icon: Icons.shopping_bag_outlined,
            title: 'Nenhum pedido ainda',
            subtitle: 'Quando um aluno comprar, o pedido aparece aqui.',
            actionLabel: 'Venda assistida',
            onAction: _openAssistedSale,
            primary: primary,
          ),
        ),
      ];
    }

    return [
      SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        sliver: SliverList.builder(
          itemCount: _orders.length,
          itemBuilder: (context, index) {
            final item = _orders[index];
            return _AnimatedIn(
              controller: _enterController,
              index: index,
              child: _OrderCard(
                order: item,
                primary: primary,
                onTap: () => _openOrder(item['_id']?.toString() ?? ''),
              ),
            );
          },
        ),
      ),
    ];
  }

  List<Widget> _buildStockSlivers(Color primary) {
    if (_products.isEmpty) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: _emptyState(
            icon: Icons.inventory_2_outlined,
            title: 'Estoque vazio',
            subtitle: 'Cadastre o primeiro produto da lojinha.',
            actionLabel: 'Cadastrar produto',
            onAction: () => _openProductForm(),
            primary: primary,
          ),
        ),
      ];
    }

    return [
      SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        sliver: SliverList.builder(
          itemCount: _products.length,
          itemBuilder: (context, index) {
            final item = _products[index];
            return _AnimatedIn(
              controller: _enterController,
              index: index,
              child: _ProductCard(
                product: item,
                primary: primary,
                onTap: () => _openProductForm(Map<String, dynamic>.from(item as Map)),
                onShare: () => _shareProduct(Map<String, dynamic>.from(item as Map)),
              ),
            );
          },
        ),
      ),
    ];
  }

  Widget _emptyState({
    required IconData icon,
    required String title,
    required String subtitle,
    required String actionLabel,
    required VoidCallback onAction,
    required Color primary,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: primary.withValues(alpha: 0.12),
                border: Border.all(color: primary.withValues(alpha: 0.25)),
              ),
              child: Icon(icon, size: 40, color: primary),
            ),
            const SizedBox(height: 18),
            Text(
              title,
              style: GoogleFonts.outfit(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(color: Colors.white54, fontSize: 13),
            ),
            const SizedBox(height: 18),
            ElevatedButton(
              onPressed: onAction,
              style: ElevatedButton.styleFrom(
                backgroundColor: primary,
                foregroundColor: Colors.black,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: Text(
                actionLabel,
                style: GoogleFonts.outfit(fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AnimatedIn extends StatelessWidget {
  const _AnimatedIn({
    required this.controller,
    required this.index,
    required this.child,
  });

  final AnimationController controller;
  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final start = (index * 0.05).clamp(0.0, 0.7);
    final end = (start + 0.35).clamp(0.0, 1.0);
    final animation = CurvedAnimation(
      parent: controller,
      curve: Interval(start, end, curve: Curves.easeOutCubic),
    );

    return AnimatedBuilder(
      animation: animation,
      builder: (context, child) {
        return Opacity(
          opacity: animation.value,
          child: Transform.translate(
            offset: Offset(0, 18 * (1 - animation.value)),
            child: child,
          ),
        );
      },
      child: child,
    );
  }
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({
    required this.order,
    required this.primary,
    required this.onTap,
  });

  final dynamic order;
  final Color primary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final name = order['guestName'] ?? 'Cliente';
    final status = order['status'] ?? 'pending_payment';
    final total = ((order['totalAmountCents'] as num?) ?? 0) / 100.0;
    final avatarUrl = order['student']?['avatarUrl'] ?? order['avatarUrl'];
    final isPaid = status == 'paid';
    final isCancelled = status == 'cancelled';

    final statusColor = isPaid
        ? const Color(0xFF00E676)
        : isCancelled
            ? Colors.redAccent
            : const Color(0xFFFF9100);
    final statusLabel = isPaid
        ? 'Pago'
        : isCancelled
            ? 'Cancelado'
            : 'Pendente';

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(22),
          child: Ink(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              color: Colors.white.withValues(alpha: 0.03),
              border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
            ),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: primary.withValues(alpha: 0.14),
                      border: Border.all(color: primary.withValues(alpha: 0.25)),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: avatarUrl != null && avatarUrl.toString().isNotEmpty
                        ? Image.network(
                            avatarUrl.toString(),
                            fit: BoxFit.cover,
                            errorBuilder: (_, error, stackTrace) =>
                                Icon(Icons.person_rounded, color: primary),
                          )
                        : Icon(Icons.person_rounded, color: primary),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name.toString(),
                          style: GoogleFonts.outfit(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: statusColor.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: statusColor.withValues(alpha: 0.35),
                            ),
                          ),
                          child: Text(
                            statusLabel,
                            style: GoogleFonts.outfit(
                              color: statusColor,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        'R\$ ${total.toStringAsFixed(2)}',
                        style: GoogleFonts.outfit(
                          color: Colors.white,
                          fontWeight: FontWeight.w900,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Icon(Icons.chevron_right_rounded, color: Colors.white30),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ProductCard extends StatelessWidget {
  const _ProductCard({
    required this.product,
    required this.primary,
    required this.onTap,
    required this.onShare,
  });

  final dynamic product;
  final Color primary;
  final VoidCallback onTap;
  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) {
    final name = product['name'] ?? 'Produto';
    final price = ((product['priceCents'] as num?) ?? 0) / 100.0;
    final stock = (product['stockQty'] as num?)?.toInt() ?? 0;
    final imageUrl = product['imageUrl']?.toString();
    final stockColor = stock <= 0
        ? Colors.redAccent
        : stock <= 3
            ? const Color(0xFFFF9100)
            : const Color(0xFF00E676);
    final stockLabel = stock <= 0
        ? 'Esgotado'
        : stock <= 3
            ? 'Baixo · $stock un.'
            : '$stock un.';

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(22),
          child: Ink(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              color: Colors.white.withValues(alpha: 0.03),
              border: Border.all(
                color: stock <= 0
                    ? Colors.redAccent.withValues(alpha: 0.25)
                    : Colors.white.withValues(alpha: 0.08),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Container(
                    width: 58,
                    height: 58,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      color: primary.withValues(alpha: 0.12),
                      border: Border.all(color: primary.withValues(alpha: 0.2)),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: imageUrl != null && imageUrl.isNotEmpty
                        ? Image.network(
                            imageUrl,
                            fit: BoxFit.cover,
                            errorBuilder: (_, error, stackTrace) =>
                                Icon(Icons.inventory_2_rounded, color: primary),
                          )
                        : Icon(Icons.inventory_2_rounded, color: primary),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name.toString(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.outfit(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Text(
                              'R\$ ${price.toStringAsFixed(2)}',
                              style: GoogleFonts.outfit(
                                color: primary,
                                fontWeight: FontWeight.w900,
                                fontSize: 14,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: stockColor.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: stockColor.withValues(alpha: 0.35),
                                ),
                              ),
                              child: Text(
                                stockLabel,
                                style: GoogleFonts.outfit(
                                  color: stockColor,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: onShare,
                    tooltip: 'Compartilhar',
                    icon: const Icon(Icons.share_outlined, color: Colors.white70, size: 20),
                  ),
                  const Icon(Icons.edit_rounded, color: Colors.white30, size: 18),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
