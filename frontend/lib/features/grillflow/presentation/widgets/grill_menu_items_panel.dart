import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../grill_theme.dart';
import '../providers/grill_menu_provider.dart';
import 'grill_product_image.dart';

class GrillMenuItemsPanel extends ConsumerStatefulWidget {
  const GrillMenuItemsPanel({super.key, this.initialCategory = 'Todos'});

  final String initialCategory;

  @override
  ConsumerState<GrillMenuItemsPanel> createState() => _GrillMenuItemsPanelState();
}

class _GrillMenuItemsPanelState extends ConsumerState<GrillMenuItemsPanel> {
  late String _selectedCategory;

  @override
  void initState() {
    super.initState();
    _selectedCategory = widget.initialCategory;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(grillMenuProvider.notifier).recarregar();
    });
  }

  @override
  Widget build(BuildContext context) {
    final todosProdutosAsync = ref.watch(grillMenuProvider);
    final categoriasAsync = ref.watch(grillMenuCategoriesProvider);
    final todosProdutos = todosProdutosAsync.valueOrNull ?? [];
    final produtos = _selectedCategory == 'Todos'
        ? todosProdutos
        : todosProdutos.where((p) => p.categoria == _selectedCategory).toList();

    return Column(
      children: [
        categoriasAsync.when(
          data: (categorias) {
            return SizedBox(
              height: 60,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                children: [
                  _buildCategoryChip('Todos'),
                  ...categorias.map((c) => _buildCategoryChip(c.nome)),
                ],
              ),
            );
          },
          loading: () => SizedBox(
            height: 60,
            child: Center(child: CircularProgressIndicator(color: grillPrimary(context))),
          ),
          error: (_, __) => const SizedBox(height: 60),
        ),
        Expanded(
          child: todosProdutosAsync.when(
            loading: () => Center(child: CircularProgressIndicator(color: grillPrimary(context))),
            error: (err, _) => Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.error_outline, color: Colors.redAccent, size: 48),
                    const SizedBox(height: 12),
                    Text(
                      'Erro ao carregar itens: $err',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white70),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: () => ref.read(grillMenuProvider.notifier).recarregar(),
                      child: const Text('Tentar novamente'),
                    ),
                  ],
                ),
              ),
            ),
            data: (_) => produtos.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.restaurant_menu, size: 64, color: Colors.white24),
                        const SizedBox(height: 16),
                        Text(
                          _selectedCategory == 'Todos'
                              ? 'Nenhum item no cardápio.'
                              : 'Nenhum item na categoria $_selectedCategory.',
                          style: const TextStyle(color: Colors.white70, fontSize: 18),
                        ),
                        const SizedBox(height: 24),
                        if (_selectedCategory == 'Todos' || todosProdutos.isEmpty)
                          ElevatedButton.icon(
                            onPressed: () => context.push('/grillflow/novo-item'),
                            icon: const Icon(Icons.add, color: Colors.white),
                            label: const Text('Adicionar Novo Item', style: TextStyle(color: Colors.white)),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: grillPrimary(context),
                              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                            ),
                          ),
                      ],
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
                    itemCount: produtos.length,
                    itemBuilder: (context, index) => _MenuItemTile(produto: produtos[index]),
                  ),
          ),
        ),
      ],
    );
  }

  Widget _buildCategoryChip(String label) {
    final isSelected = _selectedCategory == label;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: isSelected,
        onSelected: (selected) {
          if (selected) setState(() => _selectedCategory = label);
        },
        selectedColor: grillPrimary(context),
        backgroundColor: const Color(0xFF09090B).withValues(alpha: 0.8),
        labelStyle: TextStyle(
          color: isSelected ? Colors.white : Colors.white70,
          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
        ),
        side: BorderSide(
          color: isSelected ? grillPrimary(context) : const Color(0xFF1F2937),
        ),
      ),
    );
  }
}

class _MenuItemTile extends StatelessWidget {
  final Produto produto;

  const _MenuItemTile({required this.produto});

  @override
  Widget build(BuildContext context) {
    final hasImage = produto.imageUrl != null && produto.imageUrl!.isNotEmpty;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: Container(
            decoration: BoxDecoration(
              color: const Color(0xFF09090B).withValues(alpha: 0.8),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: const Color(0xFF1F2937)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.2),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () => context.push('/grillflow/produto/${produto.id}'),
                child: IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(
                        width: 108,
                        child: hasImage
                            ? GrillProductImage(imageUrl: produto.imageUrl, fit: BoxFit.cover)
                            : Container(
                                color: const Color(0xFF1F2833),
                                alignment: Alignment.center,
                                child: const Icon(Icons.fastfood, color: Colors.white38, size: 36),
                              ),
                      ),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(14, 14, 16, 14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: Text(
                                      produto.nome,
                                      style: TextStyle(
                                        color: produto.ativo ? Colors.white : Colors.white54,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16,
                                        decoration: produto.ativo ? null : TextDecoration.lineThrough,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    'R\$ ${produto.preco.toStringAsFixed(2).replaceAll('.', ',')}',
                                    style: const TextStyle(
                                      color: Colors.greenAccent,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 16,
                                    ),
                                  ),
                                ],
                              ),
                              if (!produto.ativo) ...[
                                const SizedBox(height: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: Colors.white12,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: const Text(
                                    'INATIVO',
                                    style: TextStyle(
                                      color: Colors.white54,
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                              if (produto.descricao.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                Text(
                                  produto.descricao,
                                  style: const TextStyle(color: Colors.white54, height: 1.35),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                              const SizedBox(height: 10),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: grillPrimary(context).withValues(alpha: 0.2),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  produto.categoria,
                                  style: TextStyle(
                                    color: grillPrimary(context),
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
