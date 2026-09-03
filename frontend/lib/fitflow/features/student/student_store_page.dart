import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import '../../core/auth/auth_provider.dart';
import '../shared/pix_payment_bottom_sheet.dart';
import 'package:go_router/go_router.dart';
import '../../core/config/client_config.dart';

class StudentStorePage extends ConsumerStatefulWidget {
  const StudentStorePage({super.key});

  @override
  ConsumerState<StudentStorePage> createState() => _StudentStorePageState();
}

class _StudentStorePageState extends ConsumerState<StudentStorePage> {
  bool _isLoading = true;
  String? _error;
  String? _ctId;
  String? _memberId;
  String? _subdomain;
  String? _customDomain;
  List<dynamic> _products = [];
  bool _isOrdering = false;

  @override
  void initState() {
    super.initState();
    _loadStoreData();
  }

  Future<void> _loadStoreData() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) throw Exception('Sessão expirada.');

      // Get student profile to retrieve CT ID and Member ID
      final profile = await client.query('members:getMe', {
        'token': token,
      });

      final member = profile?['member'];
      if (member == null) throw Exception('Membro não encontrado.');

      final ctId = member['ctId'];
      final memberId = member['_id'];

      // Get public products
      final productsData = await client.query('store:listPublicProducts', {
        'ctId': ctId,
      });

      // Get CT info for public sharing links
      final ctData = await client.query('cts:getPublicById', {
        'ctId': ctId,
      });

      setState(() {
        _ctId = ctId;
        _memberId = memberId;
        _products = productsData ?? [];
        if (ctData != null) {
          _subdomain = ctData['subdomain']?.toString();
          _customDomain = ctData['customDomain']?.toString();
        }
        _isLoading = false;
      });
    } catch (e) {
      final errorStr = e.toString().toLowerCase();
      final isNetwork = errorStr.contains('socketexception') ||
          errorStr.contains('handshakeexception') ||
          errorStr.contains('failed host lookup') ||
          errorStr.contains('certificate_verify_failed') ||
          errorStr.contains('connection failed') ||
          errorStr.contains('clientexception') ||
          errorStr.contains('network') ||
          errorStr.contains('offline') ||
          errorStr.contains('connection closed') ||
          errorStr.contains('connection abort');
      setState(() {
        _error = isNetwork
            ? 'Sem conexão com a internet. Verifique sua conexão e tente novamente.'
            : e.toString().replaceAll('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  Future<void> _purchaseProduct(Map<String, dynamic> product, int qty) async {
    setState(() => _isOrdering = true);

    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null || _ctId == null || _memberId == null) throw Exception('Dados inválidos para compra.');

      final result = await client.mutation('store:createOrder', {
        'token': token,
        'ctId': _ctId!,
        'buyerStudentId': _memberId!,
        'items': [
          {
            'productId': product['_id'],
            'qty': qty,
          }
        ],
      });

      if (mounted) {
        final String? paymentId = result != null ? result['paymentId']?.toString() : null;
        _showOrderSuccessDialog(product, qty, paymentId);
        await _loadStoreData(); // Refresh list to update stock
      }
    } catch (e) {
      if (mounted) {
        final errorStr = e.toString().toLowerCase();
        final isNetwork = errorStr.contains('socketexception') ||
            errorStr.contains('handshakeexception') ||
            errorStr.contains('failed host lookup') ||
            errorStr.contains('certificate_verify_failed') ||
            errorStr.contains('connection failed') ||
            errorStr.contains('clientexception') ||
            errorStr.contains('network') ||
            errorStr.contains('offline') ||
            errorStr.contains('connection closed') ||
            errorStr.contains('connection abort');
        final friendlyMsg = isNetwork
            ? 'Sem conexão com a internet. Verifique sua conexão e tente novamente.'
            : 'Erro ao finalizar compra: ${e.toString().replaceAll('Exception: ', '')}';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(friendlyMsg)),
        );
      }
    } finally {
      setState(() => _isOrdering = false);
    }
  }

  void _showOrderSuccessDialog(Map<String, dynamic> product, int qty, String? paymentId) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF121212),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.check_circle_outline, color: Colors.greenAccent),
            SizedBox(width: 8),
            Text('Pedido Realizado!', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18)),
          ],
        ),
        content: Text(
          'Seu pedido de ${qty}x "${product['name']}" foi enviado para a recepção do CT.\n\nDeseja realizar o pagamento via PIX agora para agilizar a retirada?',
          style: const TextStyle(color: Colors.white70, fontSize: 13, height: 1.4),
        ),
        actions: [
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (paymentId != null) ...[
                ElevatedButton(
                  onPressed: () async {
                    context.pop();
                    final paid = await showModalBottomSheet<bool>(
                      context: this.context,
                      isScrollControlled: true,
                      backgroundColor: Colors.transparent,
                      builder: (context) => PixPaymentBottomSheet(paymentId: paymentId),
                    );
                    if (paid == true && mounted) {
                      ScaffoldMessenger.of(this.context).showSnackBar(
                        SnackBar(
                          content: const Row(
                            children: [
                              Icon(Icons.check_circle, color: Colors.white),
                              SizedBox(width: 8),
                              Text('Pagamento confirmado! Retire seu produto na recepção.'),
                            ],
                          ),
                          backgroundColor: Colors.greenAccent.shade700,
                          behavior: SnackBarBehavior.floating,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      );
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: ClientConfig.primaryColor,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  child: const Text('Pagar agora via PIX', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                ),
                const SizedBox(height: 8),
              ],
              TextButton(
                onPressed: () => context.pop(),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                child: const Text('Pagar na recepção / Entendido', style: TextStyle(color: Colors.white54)),
              ),
            ],
          )
        ],
      ),
    );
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

  void _openPurchaseModal(Map<String, dynamic> product) {
    int qty = 1;
    final int stock = (product['stockQty'] as num?)?.toInt() ?? 0;

    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF121212),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final double price = (((product['priceCents'] as num?) ?? 0) / 100).toDouble();
            final double total = price * qty;

            return Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          product['name'] ?? '',
                          style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.share_outlined, color: Colors.white70, size: 20),
                        tooltip: 'Compartilhar Link',
                        onPressed: () => _shareProduct(product),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    product['description'] ?? 'Sem descrição',
                    style: const TextStyle(color: Colors.white54, fontSize: 12),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Quantidade', style: TextStyle(color: Colors.white, fontSize: 13)),
                      Row(
                        children: [
                          IconButton(
                            icon: const Icon(Icons.remove_circle_outline, color: Colors.white70),
                            onPressed: qty > 1
                                ? () => setModalState(() => qty--)
                                : null,
                          ),
                          Text(
                            '$qty',
                            style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                          ),
                          IconButton(
                            icon: const Icon(Icons.add_circle_outline, color: Colors.white70),
                            onPressed: qty < stock
                                ? () => setModalState(() => qty++)
                                : null,
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Divider(color: Colors.white10),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Total a pagar', style: TextStyle(color: Colors.white54, fontSize: 13)),
                      Text(
                        'R\$ ${total.toStringAsFixed(2)}',
                        style: const TextStyle(color: Colors.greenAccent, fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  ElevatedButton(
                    onPressed: _isOrdering
                        ? null
                        : () {
                            context.pop();
                            _purchaseProduct(product, qty);
                          },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: ClientConfig.primaryColor,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: _isOrdering
                        ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : const Text('Confirmar Pedido', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _showEnlargedImage(BuildContext context, List<String> imageUrls, int initialIndex, String productName) {
    int currentIndex = initialIndex;
    showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.95),
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          return Dialog(
            backgroundColor: Colors.transparent,
            insetPadding: const EdgeInsets.all(10),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Align(
                  alignment: Alignment.topRight,
                  child: IconButton(
                    icon: const Icon(Icons.close, color: Colors.white, size: 28),
                    onPressed: () => context.pop(),
                  ),
                ),
                Expanded(
                  child: PageView.builder(
                    itemCount: imageUrls.length,
                    controller: PageController(initialPage: initialIndex),
                    onPageChanged: (index) {
                      setDialogState(() {
                        currentIndex = index;
                      });
                    },
                    itemBuilder: (context, index) {
                      return InteractiveViewer(
                        minScale: 0.5,
                        maxScale: 4.0,
                        child: Center(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Image.network(
                              imageUrls[index],
                              fit: BoxFit.contain,
                              errorBuilder: (context, error, stackTrace) => const Icon(
                                Icons.broken_image_outlined,
                                color: Colors.white38,
                                size: 64,
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 12),
                if (imageUrls.length > 1) ...[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(
                      imageUrls.length,
                      (index) => Container(
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: currentIndex == index
                              ? ClientConfig.primaryColor
                              : Colors.white38,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                Text(
                  productName,
                  style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                  textAlign: TextAlign.center,
                ),
                if (imageUrls.length > 1) ...[
                  const SizedBox(height: 4),
                  Text(
                    '${currentIndex + 1} de ${imageUrls.length}',
                    style: const TextStyle(color: Colors.white38, fontSize: 12),
                  ),
                ],
                const SizedBox(height: 24),
              ],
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
      appBar: AppBar(
        backgroundColor: const Color(0xFF000000),
        title: const Text('Lojinha do CT', style: TextStyle(fontWeight: FontWeight.bold)),
        elevation: 0,
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white70),
            onPressed: _loadStoreData,
          ),
        ],
      ),
      body: _isLoading
          ? Center(
              child: CircularProgressIndicator(
                valueColor: AlwaysStoppedAnimation<Color>(ClientConfig.primaryColor),
              ),
            )
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(28.0),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.error_outline, size: 48, color: Colors.redAccent),
                        const SizedBox(height: 16),
                        Text(
                          _error!,
                          style: const TextStyle(color: Colors.redAccent),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 16),
                        ElevatedButton(
                          onPressed: _loadStoreData,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: ClientConfig.primaryColor,
                            foregroundColor: Colors.white,
                          ),
                          child: const Text('Tentar Novamente'),
                        ),
                      ],
                    ),
                  ),
                )
              : _products.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(28.0),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.storefront_outlined, size: 48, color: Colors.white.withValues(alpha: 0.35)),
                            const SizedBox(height: 16),
                            Text(
                              'Nenhum produto disponível na loja no momento.',
                              style: TextStyle(color: Colors.white.withValues(alpha: 0.45), fontSize: 15),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                    )
                  : _buildProductList(),
    );
  }

  Widget _buildProductList() {
    return ListView.builder(
      padding: const EdgeInsets.all(20.0),
      itemCount: _products.length,
      itemBuilder: (context, index) {
        final product = _products[index];
        final name = product['name'] ?? 'Produto';
        final description = product['description'] ?? 'Sem descrição';
        final double price = (((product['priceCents'] as num?) ?? 0) / 100).toDouble();
        final int inventory = (product['stockQty'] as num?)?.toInt() ?? 0;
        final hasStock = inventory > 0;

        final rawUrls = product['imageUrls'] as List<dynamic>?;
        final List<String> imageUrls = rawUrls != null
            ? rawUrls.map((e) => e.toString()).where((e) => e.isNotEmpty).toList()
            : [];
        if (imageUrls.isEmpty && product['imageUrl'] != null && product['imageUrl'].toString().isNotEmpty) {
          imageUrls.add(product['imageUrl'].toString());
        }

        return Card(
          color: const Color(0xFF121212),
          margin: const EdgeInsets.only(bottom: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: Colors.white.withValues(alpha: 0.05)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Product image
                GestureDetector(
                  onTap: imageUrls.isNotEmpty
                      ? () => _showEnlargedImage(context, imageUrls, 0, name)
                      : null,
                  child: Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.02),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: imageUrls.isNotEmpty
                        ? Stack(
                            fit: StackFit.expand,
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: Image.network(
                                  imageUrls.first,
                                  fit: BoxFit.cover,
                                  errorBuilder: (context, error, stackTrace) => Icon(Icons.shopping_bag_outlined, color: ClientConfig.primaryColor, size: 30),
                                ),
                              ),
                              if (imageUrls.length > 1)
                                Positioned(
                                  top: 4,
                                  right: 4,
                                  child: Container(
                                    padding: const EdgeInsets.all(2),
                                    decoration: BoxDecoration(
                                      color: Colors.black.withValues(alpha: 0.6),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: const Icon(
                                      Icons.photo_library_outlined,
                                      color: Colors.white70,
                                      size: 10,
                                    ),
                                  ),
                                ),
                            ],
                          )
                        : Icon(Icons.shopping_bag_outlined, color: ClientConfig.primaryColor, size: 30),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white54, fontSize: 11),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'R\$ ${price.toStringAsFixed(2)}',
                            style: const TextStyle(color: Colors.greenAccent, fontWeight: FontWeight.bold, fontSize: 14),
                          ),
                          Row(
                            children: [
                              IconButton(
                                icon: const Icon(Icons.share_outlined, color: Colors.white70, size: 20),
                                tooltip: 'Compartilhar Link',
                                constraints: const BoxConstraints(),
                                padding: const EdgeInsets.only(right: 8),
                                onPressed: () => _shareProduct(product),
                              ),
                              ElevatedButton(
                                onPressed: hasStock ? () => _openPurchaseModal(product) : null,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: ClientConfig.primaryColor,
                                  foregroundColor: Colors.white,
                                  disabledBackgroundColor: Colors.white10,
                                  disabledForegroundColor: Colors.white30,
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                ),
                                child: Text(
                                  hasStock ? 'Comprar' : 'Esgotado',
                                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
