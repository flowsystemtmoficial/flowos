import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/auth/auth_provider.dart';
import '../shared/pix_payment_bottom_sheet.dart';
import 'package:go_router/go_router.dart';

class AssistedSaleBottomSheet extends ConsumerStatefulWidget {
  const AssistedSaleBottomSheet({super.key});

  @override
  ConsumerState<AssistedSaleBottomSheet> createState() => _AssistedSaleBottomSheetState();
}

class _AssistedSaleBottomSheetState extends ConsumerState<AssistedSaleBottomSheet> {
  bool _isLoading = true;
  bool _isSubmitting = false;
  String? _error;
  List<dynamic> _students = [];
  List<dynamic> _products = [];
  bool _mpConfigured = false;
  
  String _searchQuery = '';
  Map<String, dynamic>? _selectedStudent;
  Map<String, dynamic>? _selectedProduct;
  int _quantity = 1;

  static const _orange = Color(0xFFFF6D00);

  @override
  void initState() {
    super.initState();
    _loadData();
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

      if (token == null) throw Exception('Sessão expirada. Por favor, faça login novamente.');

      final results = await Future.wait([
        client.query('members:listAllActiveStudents', {'token': token}),
        client.query('store:listAdminProducts', {'token': token}),
        client.query('cts:getMercadoPagoStatus', {'token': token}),
      ]);

      if (mounted) {
        final mpStatus = results[2];
        setState(() {
          _students = results[0] ?? [];
          _products = results[1] ?? [];
          _mpConfigured = mpStatus is Map && mpStatus['configured'] == true;
          _isLoading = false;
        });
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

  List<dynamic> get _filteredStudents {
    if (_searchQuery.trim().isEmpty) return _students;
    final query = _searchQuery.toLowerCase().trim();
    return _students.where((s) {
      final name = (s['name'] as String? ?? '').toLowerCase();
      return name.contains(query);
    }).toList();
  }

  Future<void> _submitOrder() async {
    if (_selectedStudent == null || _selectedProduct == null) return;

    if (!_mpConfigured) {
      _showSnackBar(
        'Conecte o Mercado Pago em Integrações antes de gerar PIX da loja.',
        isError: true,
      );
      return;
    }
    
    // Validar estoque no front
    final stock = _selectedProduct!['stockQty'] as num?;
    if (stock != null && _quantity > stock) {
      _showSnackBar('Quantidade solicitada é superior ao estoque disponível.', isError: true);
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) throw Exception('Sessão expirada.');

      final orderRes = await client.mutation('store:createAdminStoreOrder', {
        'token': token,
        'buyerStudentId': _selectedStudent!['_id'],
        'items': [
          {
            'productId': _selectedProduct!['_id'],
            'qty': _quantity,
          }
        ],
      });

      if (!mounted) return;

      final paymentId = orderRes?['paymentId']?.toString();
      if (paymentId == null) {
        throw Exception('Erro ao gerar pagamento Pix. Tente novamente.');
      }

      // Fecha o BottomSheet de venda assistida
      context.pop(true);

      // Abre o PixPaymentBottomSheet para apresentar o QR Code e código copia e cola
      unawaited(showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (context) => PixPaymentBottomSheet(paymentId: paymentId),
      ));

    } catch (e) {
      if (mounted) {
        _showSnackBar(e.toString().replaceAll('Exception: ', ''), isError: true);
        setState(() => _isSubmitting = false);
      }
    }
  }

  void _showSnackBar(String msg, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: isError ? Colors.red.shade900 : const Color(0xFF161616),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final keyboardHeight = MediaQuery.of(context).viewInsets.bottom;
    
    return ClipRRect(
      borderRadius: const BorderRadius.only(
        topLeft: Radius.circular(32),
        topRight: Radius.circular(32),
      ),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          padding: EdgeInsets.fromLTRB(24, 20, 24, 24 + keyboardHeight),
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.85,
          ),
          decoration: BoxDecoration(
            color: const Color(0xFF161616).withValues(alpha: 0.95),
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(32),
              topRight: Radius.circular(32),
            ),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.08),
              width: 1.0,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                'Venda Assistida',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  letterSpacing: -0.5,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 6),
              const Text(
                'Gere uma cobrança via Pix para um aluno na lojinha do CT',
                style: TextStyle(
                  color: Colors.white38,
                  fontSize: 12,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              
              if (_isLoading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 48),
                  child: Center(
                    child: CircularProgressIndicator(
                      valueColor: AlwaysStoppedAnimation<Color>(_orange),
                    ),
                  ),
                )
              else if (_error != null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Column(
                    children: [
                      Text(
                        _error!,
                        style: const TextStyle(color: Colors.redAccent, fontSize: 13),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 16),
                      ElevatedButton(
                        onPressed: _loadData,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _orange,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        child: const Text('Tentar novamente'),
                      ),
                    ],
                  ),
                )
              else
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _buildStudentSection(),
                        if (_selectedStudent != null) ...[
                          const SizedBox(height: 20),
                          const Divider(color: Colors.white10, height: 1),
                          const SizedBox(height: 20),
                          _buildProductSection(),
                        ],
                        if (_selectedStudent != null && _selectedProduct != null) ...[
                          const SizedBox(height: 20),
                          const Divider(color: Colors.white10, height: 1),
                          const SizedBox(height: 20),
                          _buildSummaryAndAction(),
                        ],
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStudentSection() {
    if (_selectedStudent != null) {
      final name = _selectedStudent!['name'] ?? 'Aluno';
      final email = _selectedStudent!['email'] ?? '';
      final avatarUrl = _selectedStudent!['avatarUrl'] as String?;

      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.03),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        ),
        child: Row(
          children: [
            CircleAvatar(
              radius: 20,
              backgroundColor: _orange.withValues(alpha: 0.12),
              backgroundImage: avatarUrl != null ? NetworkImage(avatarUrl) : null,
              child: avatarUrl == null
                  ? Text(
                      name.substring(0, 1).toUpperCase(),
                      style: const TextStyle(color: _orange, fontWeight: FontWeight.bold),
                    )
                  : null,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                  if (email.isNotEmpty)
                    Text(
                      email,
                      style: const TextStyle(color: Colors.white38, fontSize: 12),
                    ),
                ],
              ),
            ),
            TextButton(
              onPressed: () {
                setState(() {
                  _selectedStudent = null;
                  _selectedProduct = null;
                  _quantity = 1;
                });
              },
              child: const Text('Alterar', style: TextStyle(color: _orange, fontWeight: FontWeight.bold, fontSize: 13)),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          '1. Selecione o Aluno',
          style: TextStyle(color: Colors.white70, fontWeight: FontWeight.bold, fontSize: 14),
        ),
        const SizedBox(height: 10),
        TextField(
          style: const TextStyle(color: Colors.white, fontSize: 14),
          decoration: InputDecoration(
            hintText: 'Buscar por nome...',
            hintStyle: const TextStyle(color: Colors.white38),
            prefixIcon: const Icon(Icons.search, color: Colors.white38, size: 20),
            filled: true,
            fillColor: Colors.white.withValues(alpha: 0.03),
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: _orange, width: 1),
            ),
          ),
          onChanged: (val) {
            setState(() {
              _searchQuery = val;
            });
          },
        ),
        const SizedBox(height: 8),
        Container(
          constraints: const BoxConstraints(maxHeight: 180),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.02),
            borderRadius: BorderRadius.circular(14),
          ),
          child: _filteredStudents.isEmpty
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24.0),
                    child: Text('Nenhum aluno encontrado.', style: TextStyle(color: Colors.white38, fontSize: 13)),
                  ),
                )
              : ListView.builder(
                  shrinkWrap: true,
                  itemCount: _filteredStudents.length,
                  itemBuilder: (context, index) {
                    final student = _filteredStudents[index];
                    final name = student['name'] ?? 'Aluno';
                    final email = student['email'] ?? '';
                    final avatarUrl = student['avatarUrl'] as String?;

                    return Material(color: Colors.transparent, child: ListTile(
                      dense: true,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
                      leading: CircleAvatar(
                        radius: 16,
                        backgroundColor: _orange.withValues(alpha: 0.1),
                        backgroundImage: avatarUrl != null ? NetworkImage(avatarUrl) : null,
                        child: avatarUrl == null
                            ? Text(
                                name.substring(0, 1).toUpperCase(),
                                style: const TextStyle(color: _orange, fontWeight: FontWeight.bold, fontSize: 12),
                              )
                            : null,
                      ),
                      title: Text(name, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                      subtitle: email.isNotEmpty ? Text(email, style: const TextStyle(color: Colors.white38, fontSize: 11)) : null,
                      onTap: () {
                        setState(() {
                          _selectedStudent = student;
                          _searchQuery = '';
                        });
                      },
                    ));
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildProductSection() {
    if (_selectedProduct != null) {
      final name = _selectedProduct!['name'] ?? 'Produto';
      final priceCents = _selectedProduct!['priceCents'] as num? ?? 0;
      final stockQty = _selectedProduct!['stockQty'] as num?;
      final imageUrl = _selectedProduct!['imageUrl'] as String?;

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.03),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
            ),
            child: Row(
              children: [
                if (imageUrl != null && imageUrl.isNotEmpty)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.network(
                      imageUrl,
                      width: 44,
                      height: 44,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) => _buildFallbackProductIcon(),
                    ),
                  )
                else
                  _buildFallbackProductIcon(),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'R\$ ${(priceCents / 100).toStringAsFixed(2)}',
                        style: const TextStyle(color: _orange, fontWeight: FontWeight.bold, fontSize: 13),
                      ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: () {
                    setState(() {
                      _selectedProduct = null;
                      _quantity = 1;
                    });
                  },
                  child: const Text('Alterar', style: TextStyle(color: _orange, fontWeight: FontWeight.bold, fontSize: 13)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Quantidade',
                style: TextStyle(color: Colors.white70, fontWeight: FontWeight.bold, fontSize: 14),
              ),
              Row(
                children: [
                  IconButton(
                    onPressed: _quantity > 1
                        ? () {
                            setState(() => _quantity--);
                          }
                        : null,
                    icon: const Icon(Icons.remove_circle_outline, color: Colors.white54),
                  ),
                  SizedBox(
                    width: 32,
                    child: Text(
                      '$_quantity',
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                      textAlign: TextAlign.center,
                    ),
                  ),
                  IconButton(
                    onPressed: (stockQty == null || _quantity < stockQty)
                        ? () {
                            setState(() => _quantity++);
                          }
                        : null,
                    icon: Icon(
                      Icons.add_circle_outline,
                      color: (stockQty == null || _quantity < stockQty) ? _orange : Colors.white24,
                    ),
                  ),
                ],
              ),
            ],
          ),
          if (stockQty != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                'Estoque disponível: $stockQty unidades',
                style: TextStyle(
                  color: _quantity >= stockQty ? Colors.redAccent : Colors.white38,
                  fontSize: 11,
                ),
                textAlign: TextAlign.end,
              ),
            ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          '2. Selecione o Produto',
          style: TextStyle(color: Colors.white70, fontWeight: FontWeight.bold, fontSize: 14),
        ),
        const SizedBox(height: 10),
        _products.isEmpty
            ? Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.01),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Center(
                  child: Text('Nenhum produto cadastrado na lojinha.', style: TextStyle(color: Colors.white38, fontSize: 13)),
                ),
              )
            : ListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _products.length,
                itemBuilder: (context, index) {
                  final prod = _products[index];
                  final name = prod['name'] ?? 'Produto';
                  final priceCents = prod['priceCents'] as num? ?? 0;
                  final stockQty = prod['stockQty'] as num?;
                  final imageUrl = prod['imageUrl'] as String?;
                  final bool isOutOfStock = stockQty != null && stockQty <= 0;

                  return Card(
                    color: Colors.white.withValues(alpha: 0.01),
                    elevation: 0,
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                      side: BorderSide(color: Colors.white.withValues(alpha: 0.05)),
                    ),
                    child: Material(color: Colors.transparent, child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      leading: imageUrl != null && imageUrl.isNotEmpty
                          ? ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: Image.network(
                                imageUrl,
                                width: 40,
                                height: 40,
                                fit: BoxFit.cover,
                                errorBuilder: (context, error, stackTrace) => _buildFallbackProductIcon(),
                              ),
                            )
                          : _buildFallbackProductIcon(),
                      title: Text(
                        name,
                        style: TextStyle(
                          color: isOutOfStock ? Colors.white38 : Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 2),
                          Text(
                            'R\$ ${(priceCents / 100).toStringAsFixed(2)}',
                            style: TextStyle(
                              color: isOutOfStock ? Colors.white24 : _orange,
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                          if (stockQty != null) ...[
                            const SizedBox(height: 2),
                            Text(
                              isOutOfStock ? 'Sem estoque' : 'Estoque: $stockQty',
                              style: TextStyle(
                                color: isOutOfStock ? Colors.redAccent.withValues(alpha: 0.7) : Colors.white38,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ],
                      ),
                      trailing: isOutOfStock
                          ? const Icon(Icons.block, color: Colors.white24)
                          : const Icon(Icons.chevron_right, color: Colors.white38),
                      onTap: isOutOfStock
                          ? null
                          : () {
                              setState(() {
                                _selectedProduct = prod;
                                _quantity = 1;
                              });
                            },
                    )),
                  );
                },
              ),
      ],
    );
  }

  Widget _buildFallbackProductIcon() {
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(8),
      ),
      child: const Icon(Icons.shopping_bag_outlined, color: Colors.white38, size: 20),
    );
  }

  Widget _buildSummaryAndAction() {
    final priceCents = _selectedProduct!['priceCents'] as num? ?? 0;
    final total = (priceCents * _quantity) / 100;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: _orange.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: _orange.withValues(alpha: 0.15)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Total do Pedido',
                style: TextStyle(color: Colors.white70, fontSize: 14, fontWeight: FontWeight.bold),
              ),
              Text(
                'R\$ ${total.toStringAsFixed(2)}',
                style: const TextStyle(color: _orange, fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        ElevatedButton(
          onPressed: _isSubmitting ? null : _submitOrder,
          style: ElevatedButton.styleFrom(
            backgroundColor: _orange,
            foregroundColor: Colors.white,
            disabledBackgroundColor: _orange.withValues(alpha: 0.5),
            padding: const EdgeInsets.symmetric(vertical: 16),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            elevation: 0,
          ),
          child: _isSubmitting
              ? const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                )
              : const Text(
                  'Gerar Pagamento Pix',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
        ),
      ],
    );
  }
}
