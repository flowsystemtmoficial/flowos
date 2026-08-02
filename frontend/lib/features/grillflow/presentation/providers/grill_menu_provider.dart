import 'package:flutter_riverpod/flutter_riverpod.dart';

class Produto {
  final String id;
  final String nome;
  final String descricao;
  final double preco;
  final String categoria;
  final String? imageUrl; // Optional image URL for later

  Produto({
    required this.id,
    required this.nome,
    required this.descricao,
    required this.preco,
    required this.categoria,
    this.imageUrl,
  });
}

class GrillMenuNotifier extends Notifier<List<Produto>> {
  @override
  List<Produto> build() {
    // Return some mock items so the menu isn't completely empty initially
    return [
      Produto(
        id: '1',
        nome: 'Picanha Premium',
        descricao: 'Picanha grelhada servida com arroz, farofa e vinagrete.',
        preco: 120.0,
        categoria: 'Carnes',
      ),
      Produto(
        id: '2',
        nome: 'Cerveja Artesanal',
        descricao: 'IPA 500ml',
        preco: 25.0,
        categoria: 'Bebidas',
      ),
    ];
  }

  void adicionarProduto(Produto produto) {
    state = [...state, produto];
  }

  void removerProduto(String id) {
    state = state.where((p) => p.id != id).toList();
  }

  void editarProduto(Produto produtoEditado) {
    state = state.map((p) => p.id == produtoEditado.id ? produtoEditado : p).toList();
  }
}

final grillMenuProvider = NotifierProvider<GrillMenuNotifier, List<Produto>>(() {
  return GrillMenuNotifier();
});
