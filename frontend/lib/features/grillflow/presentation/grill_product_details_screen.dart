import 'dart:ui';
import 'package:flutter/material.dart';
import 'grill_theme.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'providers/grill_menu_provider.dart';
import 'widgets/grill_product_image.dart';

const _kSurface = Color(0xFF1F2833);

class GrillProductDetailsScreen extends ConsumerWidget {
  final String productId;

  const GrillProductDetailsScreen({super.key, required this.productId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final produtosAsync = ref.watch(grillMenuProvider);
    final produtos = produtosAsync.valueOrNull ?? [];
    // Tenta encontrar o produto pelo ID. Se não achar (ex: foi apagado), volta.
    final produto = produtos.where((p) => p.id == productId).firstOrNull;

    if (produto == null) {
      return Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            elevation: 0,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back, color: Colors.white),
              onPressed: () => context.pop(),
            ),
          ),
          body: const Center(
            child: Text('Produto não encontrado.', style: TextStyle(color: Colors.white)),
          ),
        );
    }

    return Scaffold(
        backgroundColor: Colors.transparent,
        body: CustomScrollView(
          slivers: [
          SliverAppBar(
            backgroundColor: Colors.transparent,
            expandedHeight: 300,
            pinned: true,
            leading: IconButton(
              icon: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.5),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.arrow_back, color: Colors.white, size: 20),
              ),
              onPressed: () => context.pop(),
            ),
            actions: [
              IconButton(
                icon: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.blueAccent.withValues(alpha: 0.2),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.edit, color: Colors.blueAccent, size: 20),
                ),
                onPressed: () => context.push('/grillflow/editar-item/${produto.id}'),
              ),
              IconButton(
                icon: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.redAccent.withValues(alpha: 0.2),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.delete_outline, color: Colors.redAccent, size: 20),
                ),
                onPressed: () {
                  ref.read(grillMenuProvider.notifier).removerProduto(produto.id);
                  context.pop();
                },
              ),
              const SizedBox(width: 8),
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: _buildProductImage(produto),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              decoration: BoxDecoration(
                                color: grillPrimary(context).withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: grillPrimary(context).withValues(alpha: 0.3)),
                              ),
                              child: Text(
                                produto.categoria.toUpperCase(),
                                style: TextStyle(
                                  color: grillPrimary(context),
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 1.0,
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              produto.nome,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 28,
                                fontWeight: FontWeight.bold,
                                height: 1.2,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 16),
                      Text(
                        'R\$ ${produto.preco.toStringAsFixed(2).replaceAll('.', ',')}',
                        style: TextStyle(
                          color: grillPrimary(context),
                          fontSize: 24,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 32),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFF09090B).withValues(alpha: 0.7),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFF1F2937)),
                    ),
                    child: SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        produto.ativo ? 'Item ativo no cardápio' : 'Item desativado',
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        produto.ativo
                            ? 'Aparece em mesas, balcão e delivery'
                            : 'Oculto nas vendas até reativar',
                        style: const TextStyle(color: Colors.white54, fontSize: 12),
                      ),
                      value: produto.ativo,
                      activeColor: grillPrimary(context),
                      onChanged: (value) async {
                        try {
                          await ref.read(grillMenuProvider.notifier).setProdutoAtivo(produto.id, value);
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(value ? 'Item ativado' : 'Item desativado'),
                                behavior: SnackBarBehavior.floating,
                              ),
                            );
                          }
                        } catch (e) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('Erro: $e')),
                            );
                          }
                        }
                      },
                    ),
                  ),
                  const SizedBox(height: 24),
                  const Text(
                    'Descrição',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    produto.descricao.isNotEmpty ? produto.descricao : 'Sem descrição detalhada para este produto.',
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 16,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 120), // Bottom padding
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProductImage(Produto produto) {
    if (produto.imageUrl != null && produto.imageUrl!.isNotEmpty) {
      return GrillProductImage(imageUrl: produto.imageUrl);
    }
    
    // Placeholder estilizado
    return Stack(
      fit: StackFit.expand,
      children: [
        ClipRRect(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 12.0, sigmaY: 12.0),
            child: Container(
              decoration: BoxDecoration(
                color: const Color(0xFF09090B).withValues(alpha: 0.8),
                border: Border(
                  bottom: BorderSide(
                    color: const Color(0xFF1F2937),
                    width: 1.0,
                  ),
                ),
              ),
              child: const Center(
                child: Icon(Icons.restaurant_menu, size: 80, color: Colors.white12),
              ),
            ),
          ),
        ),
        // Gradiente para suavizar a transição com o fundo preto
        Positioned(
          bottom: 0,
          left: 0,
          right: 0,
          height: 100,
          child: Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.bottomCenter,
                end: Alignment.topCenter,
                colors: [
                  Color(0xFF0B0C10),
                  Colors.transparent,
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
