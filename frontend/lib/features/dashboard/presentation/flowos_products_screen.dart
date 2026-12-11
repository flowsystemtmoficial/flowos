import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/widgets/flow_header.dart';
import '../../../core/theme/flow_background.dart';
import '../../../core/auth/auth_service.dart';
import '../../../core/auth/fga_permissions.dart';
import '../data/products_repository.dart';

const Color scaffoldBgColor = Color(0xFF0B0C10);
const Color surfaceColor = Color(0xFF1F2833);
const Color accentColor = Color(0xFF007788);
const Color textPrimary = Colors.white;
const Color textSecondary = Color(0xFFC5C6C7);

class FlowOSProductsScreen extends ConsumerStatefulWidget {
  const FlowOSProductsScreen({super.key});

  @override
  ConsumerState<FlowOSProductsScreen> createState() => _FlowOSProductsScreenState();
}

class _FlowOSProductsScreenState extends ConsumerState<FlowOSProductsScreen> {
  List<Map<String, dynamic>> _allProducts = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadProducts();
  }

  Future<void> _loadProducts() async {
    final products = await ProductsRepository.loadAll(ref);
    if (!mounted) return;
    setState(() {
      _allProducts = products;
      _loading = false;
    });
  }

  Future<void> _openCreateForm() async {
    final created = await context.push<bool>('/admin/products/new');
    if (created == true) _loadProducts();
  }

  Future<void> _openEditForm(Map<String, dynamic> product) async {
    final edited = await context.push<bool>('/admin/products/${product['id']}/edit', extra: product);
    if (edited == true) _loadProducts();
  }

  @override
  Widget build(BuildContext context) {
    final currentUser = ref.watch(currentUserProvider);
    final permissions = getPermissions(currentUser?.email);

    final products = _allProducts.where((p) => permissions.hasFullAdmin || permissions.allowedProductIds.contains(p['id'])).toList();

    return FlowBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: FlowHeader(
          title: 'PRODUTOS',
          icon: Icons.apps_outlined,
          automaticallyImplyLeading: true,
          centerTitle: true,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back, color: Colors.white),
            onPressed: () => context.pop(),
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.add, color: Colors.white),
              tooltip: 'Novo produto',
              onPressed: _openCreateForm,
            ),
          ],
        ),
        body: SafeArea(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : LayoutBuilder(
                  builder: (context, constraints) {
                    final bool isWeb = constraints.maxWidth >= 900;
                    return GridView.builder(
                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: isWeb ? 2 : 1,
                        mainAxisSpacing: 24,
                        crossAxisSpacing: 24,
                        mainAxisExtent: isWeb ? 180.0 : 160.0,
                      ),
                      itemCount: products.length,
                      itemBuilder: (context, index) {
                        final product = products[index];
                        return _buildProductCard(context, product);
                      },
                    );
                  },
                ),
        ),
      ),
    );
  }

  Widget _buildProductCard(BuildContext context, Map<String, dynamic> product) {
    final Color prodColor = product['color'] as Color;
    final String? coverPath = product['coverPath'] as String?;
    final String eyebrow = product['eyebrow'] as String;
    final String status = product['status'] as String? ?? 'active';
    final double screenWidth = MediaQuery.of(context).size.width;
    final bool isWeb = screenWidth >= 900;
    final double cardHeight = isWeb ? 180.0 : 160.0;

    return Container(
      height: cardHeight,
      decoration: BoxDecoration(
        color: const Color(0xFF16161C).withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.06),
          width: 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.2),
            blurRadius: 15,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12.0, sigmaY: 12.0),
          child: Stack(
            children: [
              // Imagem de capa com Fade à direita
              if (coverPath != null)
                Positioned.fill(
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: FractionallySizedBox(
                      widthFactor: 0.7,
                      child: ShaderMask(
                        shaderCallback: (rect) {
                          return LinearGradient(
                            begin: Alignment.centerRight,
                            end: Alignment.centerLeft,
                            colors: [
                              Colors.black.withValues(alpha: 0.55),
                              Colors.transparent,
                            ],
                          ).createShader(rect);
                        },
                        blendMode: BlendMode.dstIn,
                        child: Image.asset(
                          coverPath,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) => Container(
                            color: prodColor.withValues(alpha: 0.2),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              // InkWell interativo
              Positioned.fill(
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () {
                      context.push('/admin/products/${product['id']}', extra: product);
                    },
                    borderRadius: BorderRadius.circular(24),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 22.0, vertical: 20.0),
                      child: Row(
                        children: [
                          // Icon/Logo Container on the left
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: prodColor.withValues(alpha: 0.15),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: prodColor.withValues(alpha: 0.2),
                                width: 1.5,
                              ),
                            ),
                            child: product.containsKey('logoAsset')
                                ? Image.asset(
                                    product['logoAsset'] as String,
                                    width: 32,
                                    height: 32,
                                    fit: BoxFit.contain,
                                  )
                                : Icon(
                                    product['icon'] as IconData,
                                    color: prodColor,
                                    size: 32,
                                  ),
                          ),
                          const SizedBox(width: 20),
                          // Conteúdo de Textos
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                // Eyebrow neon superior + status
                                Row(
                                  children: [
                                    Text(
                                      eyebrow,
                                      style: GoogleFonts.inter(
                                        color: prodColor,
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 1.5,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: productStatusColor(status).withValues(alpha: 0.15),
                                        borderRadius: BorderRadius.circular(6),
                                        border: Border.all(color: productStatusColor(status).withValues(alpha: 0.4), width: 1),
                                      ),
                                      child: Text(
                                        productStatusLabel(status),
                                        style: GoogleFonts.inter(
                                          color: productStatusColor(status),
                                          fontSize: 8.5,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: 0.5,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                // Título Principal
                                Text(
                                  product['name'] as String,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.inter(
                                    color: Colors.white,
                                    fontSize: isWeb ? 22 : 20,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: -0.2,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                // Descrição do Módulo
                                Text(
                                  product['description'] as String,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.inter(
                                    color: Colors.white.withValues(alpha: 0.6),
                                    fontSize: 12,
                                    fontWeight: FontWeight.w400,
                                    height: 1.3,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          // Botão de editar
                          Material(
                            color: Colors.transparent,
                            shape: const CircleBorder(),
                            child: InkWell(
                              customBorder: const CircleBorder(),
                              onTap: () => _openEditForm(product),
                              child: Padding(
                                padding: const EdgeInsets.all(8),
                                child: Icon(
                                  Icons.edit_outlined,
                                  color: Colors.white.withValues(alpha: 0.6),
                                  size: 20,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          // Chevron à direita iluminado na cor do glow
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: prodColor.withValues(alpha: 0.1),
                              border: Border.all(
                                color: prodColor.withValues(alpha: 0.15),
                                width: 1,
                              ),
                            ),
                            child: Icon(
                              Icons.chevron_right_rounded,
                              color: prodColor,
                              size: 20,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
