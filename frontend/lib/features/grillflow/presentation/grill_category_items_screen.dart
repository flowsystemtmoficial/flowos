import 'dart:ui';
import 'package:flutter/material.dart';
import 'grill_theme.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'providers/grill_menu_provider.dart';
import 'widgets/grill_product_image.dart';

const _kBackground = Color(0xFF0B0C10);
const _kSurface = Color(0xFF1F2833);

class GrillCategoryItemsScreen extends ConsumerStatefulWidget {
  final String category;
  
  const GrillCategoryItemsScreen({
    super.key,
    required this.category,
  });

  @override
  ConsumerState<GrillCategoryItemsScreen> createState() => _GrillCategoryItemsScreenState();
}

class _GrillCategoryItemsScreenState extends ConsumerState<GrillCategoryItemsScreen> {
  late String _selectedCategory;

  @override
  void initState() {
    super.initState();
    _selectedCategory = widget.category;
  }

  @override
  Widget build(BuildContext context) {
    final todosProdutosAsync = ref.watch(grillMenuProvider);
    final categoriasAsync = ref.watch(grillMenuCategoriesProvider);
    
    final todosProdutos = todosProdutosAsync.valueOrNull ?? [];
    final produtos = _selectedCategory == 'Todos' 
        ? todosProdutos 
        : todosProdutos.where((p) => p.categoria == _selectedCategory).toList();

    return Scaffold(
        backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text(
          'Gerenciar Itens',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => context.pop(),
        ),
        actions: [
          IconButton(
            icon: Icon(Icons.menu_book_outlined, color: grillPrimary(context)),
            tooltip: 'Biblioteca de itens',
            onPressed: () => context.push('/grillflow/cardapio/biblioteca'),
          ),
          IconButton(
            icon: Icon(Icons.add, color: grillPrimary(context)),
            onPressed: () => context.push('/grillflow/novo-item'),
          ),
        ],
      ),
      body: Column(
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
            loading: () => SizedBox(height: 60, child: Center(child: CircularProgressIndicator(color: grillPrimary(context)))),
            error: (e, st) => const SizedBox(height: 60),
          ),
          Expanded(
            child: produtos.isEmpty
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
              padding: const EdgeInsets.all(16),
              itemCount: produtos.length,
              itemBuilder: (context, index) {
                final p = produtos[index];
                return Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(24),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 12.0, sigmaY: 12.0),
                      child: Container(
                        decoration: BoxDecoration(
                          color: const Color(0xFF09090B).withValues(alpha: 0.8),
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(
                            color: const Color(0xFF1F2937),
                            width: 1.0,
                          ),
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
                          child: ListTile(
                            onTap: () => context.push('/grillflow/produto/${p.id}'),
                            contentPadding: const EdgeInsets.all(16),
                            leading: ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: BackdropFilter(
                                filter: ImageFilter.blur(sigmaX: 12.0, sigmaY: 12.0),
                                child: Container(
                                  width: 56,
                                  height: 56,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF09090B).withValues(alpha: 0.8),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: const Color(0xFF1F2937),
                                      width: 1.0,
                                    ),
                                  ),
                                  child: SizedBox(
                                    width: 56,
                                    height: 56,
                                    child: p.imageUrl != null && p.imageUrl!.isNotEmpty
                                        ? ClipRRect(
                                            borderRadius: BorderRadius.circular(11),
                                            child: GrillProductImage(imageUrl: p.imageUrl),
                                          )
                                        : const Icon(Icons.fastfood, color: Colors.white54),
                                  ),
                                ),
                              ),
                            ),
                            title: Text(
                              p.nome,
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                            ),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const SizedBox(height: 4),
                                Text(
                                  p.descricao,
                                  style: const TextStyle(color: Colors.white54),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: grillPrimary(context).withValues(alpha: 0.2),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    p.categoria,
                                    style: TextStyle(color: grillPrimary(context), fontSize: 12, fontWeight: FontWeight.bold),
                                  ),
                                ),
                              ],
                            ),
                            trailing: Text(
                              'R\$ ${p.preco.toStringAsFixed(2).replaceAll('.', ',')}',
                              style: const TextStyle(color: Colors.greenAccent, fontWeight: FontWeight.bold, fontSize: 16),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryChip(String label) {
    final isSelected = _selectedCategory == label;
    return Padding(
      padding: const EdgeInsets.only(right: 8.0),
      child: ChoiceChip(
        label: Text(label),
        selected: isSelected,
        onSelected: (selected) {
          if (selected) {
            setState(() {
              _selectedCategory = label;
            });
          }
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
