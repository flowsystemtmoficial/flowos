import 'package:flutter/material.dart';
import '../grill_theme.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/app_config.dart';
import '../../../../grillflow/core/config/client_config.dart' as grill_config;
import '../providers/grill_menu_provider.dart';
import '../providers/grill_pdv_provider.dart';
import 'grill_caixa_closed_banner.dart';
import 'grill_product_image.dart';
import 'dart:ui';

const _kBackground = Color(0xFF0B0C10);
const _kSurface = Color(0xFF1F2833);
const _kTextSec = Color(0xFFC5C6C7);

class GrillAddOrderSheet extends ConsumerStatefulWidget {
  final int mesaNumero;

  const GrillAddOrderSheet({super.key, required this.mesaNumero});

  @override
  ConsumerState<GrillAddOrderSheet> createState() => _GrillAddOrderSheetState();
}

class _GrillAddOrderSheetState extends ConsumerState<GrillAddOrderSheet> {
  final Map<String, int> _quantidades = {};
  final Map<String, String> _observacoes = {};
  String _searchQuery = '';

  void _increment(String id) {
    setState(() {
      _quantidades[id] = (_quantidades[id] ?? 0) + 1;
    });
  }

  void _decrement(String id) {
    setState(() {
      if ((_quantidades[id] ?? 0) > 0) {
        _quantidades[id] = _quantidades[id]! - 1;
      }
    });
  }

  double _calcularTotal(List<Produto> produtos) {
    double total = 0;
    for (var p in produtos) {
      final qtd = _quantidades[p.id] ?? 0;
      total += p.preco * qtd;
    }
    return total;
  }

  Future<void> _confirmarPedido(List<Produto> produtos) async {
    if (!guardGrillCaixaOpen(ref, context)) return;

    final List<Map<String, dynamic>> itemsParaEnviar = [];
    
    for (var p in produtos) {
      final qtd = _quantidades[p.id] ?? 0;
      if (qtd > 0) {
        itemsParaEnviar.add({
          'id': p.id,
          'nome': p.nome,
          'qtd': qtd,
          'preco': p.preco,
          if (p.imageUrl != null && p.imageUrl!.isNotEmpty) 'imageUrl': p.imageUrl,
          if (_observacoes[p.id]?.isNotEmpty == true) 'observacao': _observacoes[p.id],
        });
      }
    }

    if (itemsParaEnviar.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Selecione ao menos um item.')),
      );
      return;
    }

    try {
      await ref.read(grillPdvProvider.notifier).adicionarItensMesa(widget.mesaNumero, itemsParaEnviar);
      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Pedido adicionado com sucesso!')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao adicionar pedido: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final produtosAsync = ref.watch(grillMenuProvider);
    final produtos = produtosAsync.valueOrNull ?? [];
    final total = _calcularTotal(produtos);
    final config = ref.watch(appConfigProvider);
    final primary = config.primaryColor;
    final secondary = grill_config.ClientConfig.isCustomClient
        ? grill_config.ClientConfig.secondaryColor
        : kGrillAmbarFallback;
    final selecionados = produtos.where((p) => (_quantidades[p.id] ?? 0) > 0).toList();

    return Theme(
      data: Theme.of(context).copyWith(
        colorScheme: Theme.of(context).colorScheme.copyWith(
          primary: primary,
          secondary: secondary,
        ),
      ),
      child: ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12.0, sigmaY: 12.0),
        child: Container(
          height: MediaQuery.of(context).size.height * 0.75,
          decoration: BoxDecoration(
            color: const Color(0xCC09090B),
            border: Border(top: BorderSide(color: Colors.white.withValues(alpha: 0.1), width: 1)),
          ),
          child: Column(
            children: [
              // Header
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      primary.withValues(alpha: 0.18),
                      Colors.white.withValues(alpha: 0.03),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  border: Border(
                    bottom: BorderSide(color: primary.withValues(alpha: 0.35), width: 1),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Adicionar à Mesa ${widget.mesaNumero}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, color: Colors.white),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              ),

          
          // Campo de busca
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            child: TextField(
              onChanged: (value) {
                setState(() {
                  _searchQuery = value.toLowerCase();
                });
              },
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText: 'Buscar produto...',
                hintStyle: TextStyle(color: _kTextSec.withValues(alpha: 0.5)),
                prefixIcon: Icon(Icons.search, color: _kTextSec.withValues(alpha: 0.5)),
                filled: true,
                fillColor: Colors.white.withValues(alpha: 0.05),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.symmetric(vertical: 0),
              ),
            ),
          ),

          // Lista de Produtos
          Expanded(
            child: Builder(
              builder: (context) {
                final filteredProdutos = produtos.where((p) => p.nome.toLowerCase().contains(_searchQuery)).toList();
                
                // Group by category
                final Map<String, List<Produto>> grouped = {};
                for (var p in filteredProdutos) {
                  final cat = p.categoria.isNotEmpty ? p.categoria : 'Sem Categoria';
                  grouped.putIfAbsent(cat, () => []).add(p);
                }
                
                final categorias = grouped.keys.toList()..sort();
                
                return ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: categorias.length,
                  itemBuilder: (context, index) {
                    final categoria = categorias[index];
                    final itens = grouped[categoria]!;
                    
                    return Theme(
                      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                      child: ExpansionTile(
                        initiallyExpanded: _searchQuery.isNotEmpty,
                        iconColor: grillPrimary(context),
                        collapsedIconColor: _kTextSec,
                        title: Text(
                          categoria,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        children: itens.map((p) {
                          final qtd = _quantidades[p.id] ?? 0;
                          final selected = qtd > 0;
                          return Container(
                            margin: const EdgeInsets.only(bottom: 12),
                            decoration: BoxDecoration(
                              color: selected
                                  ? primary.withValues(alpha: 0.08)
                                  : Colors.white.withValues(alpha: 0.03),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: selected
                                    ? primary.withValues(alpha: 0.45)
                                    : Colors.white.withValues(alpha: 0.06),
                              ),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(12),
                                    child: SizedBox(
                                      width: 64,
                                      height: 64,
                                      child: GrillProductImage(
                                        imageUrl: p.imageUrl,
                                        fit: BoxFit.cover,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          p.nome,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 16,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          'R\$ ${p.preco.toStringAsFixed(2).replaceAll('.', ',')}',
                                          style: TextStyle(
                                            color: secondary,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  // Controles de quantidade
                                  Row(
                                    children: [
                                      IconButton(
                                        onPressed: () => _decrement(p.id),
                                        icon: Icon(Icons.remove_circle_outline, color: primary),
                                      ),
                                      SizedBox(
                                        width: 32,
                                        child: Text(
                                          '$qtd',
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            color: selected ? primary : Colors.white,
                                            fontSize: 16,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                      IconButton(
                                        onPressed: () => _increment(p.id),
                                        icon: Icon(Icons.add_circle_outline, color: primary),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                              if (qtd > 0)
                                Padding(
                                  padding: const EdgeInsets.only(top: 8),
                                  child: TextField(
                                    onChanged: (v) => _observacoes[p.id] = v,
                                    style: const TextStyle(color: Colors.white, fontSize: 13),
                                    decoration: InputDecoration(
                                      hintText: 'Observação (ex: sem cebola)',
                                      hintStyle: TextStyle(color: _kTextSec.withValues(alpha: 0.5), fontSize: 12),
                                      isDense: true,
                                      filled: true,
                                      fillColor: Colors.white.withValues(alpha: 0.04),
                                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
                                      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                    ),
                                  ),
                                ),
                                ],
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    );
                  },
                );
              }
            ),
          ),
          
          if (selecionados.isNotEmpty)
            Container(
              height: 92,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: primary.withValues(alpha: 0.06),
                border: Border(
                  top: BorderSide(color: primary.withValues(alpha: 0.2)),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Itens selecionados',
                    style: TextStyle(
                      color: primary,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: selecionados.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 10),
                      itemBuilder: (context, index) {
                        final p = selecionados[index];
                        final qtd = _quantidades[p.id] ?? 0;
                        return Column(
                          children: [
                            Stack(
                              clipBehavior: Clip.none,
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(10),
                                  child: SizedBox(
                                    width: 48,
                                    height: 48,
                                    child: GrillProductImage(
                                      imageUrl: p.imageUrl,
                                      fit: BoxFit.cover,
                                    ),
                                  ),
                                ),
                                Positioned(
                                  right: -4,
                                  top: -4,
                                  child: Container(
                                    padding: const EdgeInsets.all(4),
                                    decoration: BoxDecoration(
                                      color: primary,
                                      shape: BoxShape.circle,
                                    ),
                                    child: Text(
                                      '$qtd',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),

          // Footer / Checkout
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.03),
              border: Border(top: BorderSide(color: primary.withValues(alpha: 0.25))),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Total do Pedido',
                        style: TextStyle(color: _kTextSec, fontSize: 14),
                      ),
                      Text(
                        'R\$ ${total.toStringAsFixed(2).replaceAll('.', ',')}',
                        style: TextStyle(
                          color: primary,
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
                ElevatedButton(
                  onPressed: total > 0 ? () => _confirmarPedido(produtos) : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primary,
                    disabledBackgroundColor: primary.withValues(alpha: 0.3),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text(
                    'Confirmar',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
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
),
    );
  }
}
