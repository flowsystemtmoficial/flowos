import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import '../../core/auth/auth_provider.dart';
import '../../core/widgets/animated_background.dart';

class StoreProductsListPage extends ConsumerStatefulWidget {
  const StoreProductsListPage({super.key});

  @override
  ConsumerState<StoreProductsListPage> createState() => _StoreProductsListPageState();
}

class _StoreProductsListPageState extends ConsumerState<StoreProductsListPage> with TickerProviderStateMixin {
  bool _isLoading = true;
  List<dynamic> _products = [];
  String? _error;
  String? _subdomain;
  String? _customDomain;

  late AnimationController _listAnimationController;

  @override
  void initState() {
    super.initState();
    _listAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );
    _fetchData();
  }

  @override
  void dispose() {
    _listAnimationController.dispose();
    super.dispose();
  }

  Future<void> _fetchData() async {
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

      final prodRes = await client.query('store:listAdminProducts', {
        'token': token,
      });

      if (mounted) {
        setState(() {
          _products = prodRes ?? [];
          _isLoading = false;
        });
        _listAnimationController.forward(from: 0.0);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString().replaceAll('Exception: ', '');
          _isLoading = false;
        });
      }
    }
  }

  String _getProductUrl(String productId) {
    final domain = _customDomain?.trim();
    if (domain != null && domain.isNotEmpty) {
      final cleanDomain = domain.replaceAll(RegExp(r'^https?://'), '');
      return 'https://$cleanDomain/loja/produto/$productId';
    }
    final sub = _subdomain?.trim();
    if (sub != null && sub.isNotEmpty) {
      return 'https://$sub.fightflowtm.com.br/loja/produto/$productId';
    }
    return 'https://fightflowtm.com.br/loja/produto/$productId';
  }

  Future<void> _shareProduct(Map<String, dynamic> product) async {
    final productId = product['_id']?.toString() ?? '';
    final name = product['name']?.toString() ?? 'Produto';
    final url = _getProductUrl(productId);

    try {
      await SharePlus.instance.share(
        ShareParams(
          text: 'Confira "$name" na nossa lojinha: $url',
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao compartilhar: $e')),
        );
      }
    }
  }

  void _navigateToProductForm([Map<String, dynamic>? product]) async {
    final result = await context.push<bool>('/admin/marketing/loja/formulario', extra: product);
    if (result == true) {
      _fetchData();
    }
  }

  Widget _buildAnimatedItem({required int index, required Widget child}) {
    final animation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _listAnimationController,
        curve: Interval(
          (index * 50) / 1000 > 0.9 ? 0.9 : (index * 50) / 1000,
          ((index * 50) + 350) / 1000 > 1.0 ? 1.0 : ((index * 50) + 350) / 1000,
          curve: Curves.easeOutCubic,
        ),
      ),
    );

    return AnimatedBuilder(
      animation: animation,
      builder: (context, widget) {
        return Opacity(
          opacity: animation.value,
          child: Transform.translate(
            offset: Offset(0, 20 * (1 - animation.value)),
            child: widget,
          ),
        );
      },
      child: child,
    );
  }

  Widget _buildProductsTab() {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(
          valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF00F0FF)),
        ),
      );
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Text(
            _error!,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.redAccent),
          ),
        ),
      );
    }
    if (_products.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.inventory_2_outlined, size: 48, color: Colors.white24),
            const SizedBox(height: 16),
            const Text(
              'Nenhum produto cadastrado na lojinha.',
              style: TextStyle(color: Colors.white54),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () => _navigateToProductForm(),
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF00F0FF)),
              child: const Text('Cadastrar Primeiro', style: TextStyle(color: Colors.black)),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _fetchData,
      color: const Color(0xFF00F0FF),
      backgroundColor: const Color(0xFF1A1A1A),
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
        itemCount: _products.length,
        itemBuilder: (context, index) {
          final item = _products[index];
          final name = item['name'] ?? 'Produto';
          final priceCents = (item['priceCents'] as num?) ?? 0;
          final price = priceCents / 100;
          final stock = (item['stockQty'] as num?)?.toInt() ?? 0;

          return _buildAnimatedItem(
            index: index,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(24),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                  child: Material(
                    color: Colors.white.withValues(alpha: 0.03),
                    borderRadius: BorderRadius.circular(24),
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.08),
                        ),
                      ),
                      child: Material(color: Colors.transparent, child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        onTap: () => _navigateToProductForm(item),
                        leading: Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: const Color(
                              0xFF00F0FF,
                            ).withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child:
                              item['imageUrl'] != null &&
                                  item['imageUrl'].toString().isNotEmpty
                              ? ClipRRect(
                                  borderRadius: BorderRadius.circular(12),
                                  child: Image.network(
                                    item['imageUrl'].toString(),
                                    fit: BoxFit.cover,
                                    errorBuilder:
                                        (context, error, stackTrace) =>
                                            const Icon(
                                              Icons.inventory_2_rounded,
                                              color: Color(0xFF00F0FF),
                                            ),
                                  ),
                                )
                              : const Icon(
                                  Icons.inventory_2_rounded,
                                  color: Color(0xFF00F0FF),
                                ),
                        ),
                        title: Text(
                          name,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                        subtitle: Text(
                          'Estoque: $stock unidades',
                          style: const TextStyle(
                            color: Colors.white54,
                            fontSize: 12,
                          ),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'R\$ ${price.toStringAsFixed(2)}',
                              style: const TextStyle(
                                color: Colors.greenAccent,
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                              ),
                            ),
                            const SizedBox(width: 4),
                            IconButton(
                              icon: const Icon(
                                Icons.share_outlined,
                                color: Colors.white70,
                                size: 20,
                              ),
                              tooltip: 'Compartilhar Link',
                              onPressed: () => _shareProduct(item),
                            ),
                            const Icon(
                              Icons.edit_rounded,
                              color: Colors.white30,
                              size: 20,
                            ),
                          ],
                        ),
                      )),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF000000),
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => context.pop(),
        ),
        flexibleSpace: ClipRect(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
            child: Container(
              decoration: const BoxDecoration(
                color: Colors.transparent,
                border: Border(
                  bottom: BorderSide(
                    color: Color(0xFF1F2937),
                    width: 1.0,
                  ),
                ),
              ),
            ),
          ),
        ),
        title: const Text(
          'Estoque de Produtos',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            letterSpacing: 0.2,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.add, color: Colors.white),
            onPressed: () => _navigateToProductForm(),
          ),
        ],
      ),
      body: AnimatedBackground(
        child: SafeArea(
          child: _buildProductsTab(),
        ),
      ),
    );
  }
}
