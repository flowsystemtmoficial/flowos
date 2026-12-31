import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/network/convex_client.dart';
import '../../../../core/utils/url_helper.dart';
import '../../core/offline/grill_connectivity_service.dart';
import '../../core/offline/grill_offline_providers.dart';
import '../../core/offline/grill_sync_engine.dart';
import 'grill_pdv_provider.dart';

String? _parseProductImageUrl(dynamic raw) {
  if (raw == null) return null;
  final value = raw.toString().trim();
  if (value.isEmpty) return null;
  if (value.startsWith('asset:')) return value;
  final normalized = normalizeUrl(value);
  return normalized.isEmpty ? null : normalized;
}

double _readDouble(dynamic raw, [double fallback = 0]) {
  if (raw == null) return fallback;
  if (raw is num) return raw.toDouble();
  if (raw is String) {
    return double.tryParse(raw.replaceAll(',', '.')) ?? fallback;
  }
  return fallback;
}

class Produto {
  final String id;
  final String nome;
  final String descricao;
  final double preco;
  final String categoria;
  final String? imageUrl;
  final double estoqueAtual;
  final double estoqueMinimo;
  final double custo;
  final bool ativo;

  /// Categoria marcada como "Oculta" no cadastro.
  final bool categoriaOculta;

  /// Pode ser lançado num pedido.
  bool get aVenda => ativo && !categoriaOculta;

  Produto({
    required this.id,
    required this.nome,
    required this.descricao,
    required this.preco,
    required this.categoria,
    this.imageUrl,
    this.estoqueAtual = 0,
    this.estoqueMinimo = 0,
    this.custo = 0,
    this.ativo = true,
    this.categoriaOculta = false,
  });

  factory Produto.fromMap(Map<String, dynamic> map) {
    return Produto(
      id: map['_id'] as String? ?? '',
      nome: map['nome'] as String? ?? '',
      descricao: map['descricao'] as String? ?? '',
      preco: _readDouble(map['preco']),
      categoria: map['categoria'] as String? ?? '',
      imageUrl: _parseProductImageUrl(map['imageUrl']),
      estoqueAtual: _readDouble(map['estoqueAtual']),
      estoqueMinimo: _readDouble(map['estoqueMinimo']),
      custo: _readDouble(map['custo']),
      ativo: map['ativo'] as bool? ?? true,
      categoriaOculta: map['categoriaOculta'] as bool? ?? false,
    );
  }

  Produto copyWith({
    String? id,
    String? nome,
    String? descricao,
    double? preco,
    String? categoria,
    String? imageUrl,
    double? estoqueAtual,
    double? estoqueMinimo,
    double? custo,
    bool? ativo,
  }) {
    return Produto(
      id: id ?? this.id,
      nome: nome ?? this.nome,
      descricao: descricao ?? this.descricao,
      preco: preco ?? this.preco,
      categoria: categoria ?? this.categoria,
      imageUrl: imageUrl ?? this.imageUrl,
      estoqueAtual: estoqueAtual ?? this.estoqueAtual,
      estoqueMinimo: estoqueMinimo ?? this.estoqueMinimo,
      custo: custo ?? this.custo,
      ativo: ativo ?? this.ativo,
      categoriaOculta: categoriaOculta,
    );
  }
}

// ─── Notifier ────────────────────────────────────────────────────────────────

class GrillMenuNotifier extends AsyncNotifier<List<Produto>> {
  @override
  Future<List<Produto>> build() async {
    ref.watch(grillOfflineOrgBootstrapProvider);
    return _fetchMenu();
  }

  Future<List<Produto>> _fetchMenu() async {
    final orgSlug = await ref.read(grillOrgSlugProvider.future);
    if (orgSlug == null) return [];

    final db = await ref.read(grillLocalDatabaseProvider.future);
    final isOnline = ref.read(grillIsOnlineProvider).maybeWhen(data: (v) => v, orElse: () => true);

    if (!isOnline) {
      final cached = await db.getCache(orgSlug, 'menu');
      final list = cached as List<dynamic>? ?? [];
      return list.map((m) => Produto.fromMap(m as Map<String, dynamic>)).toList();
    }

    try {
      final convex = ref.read(convexClientProvider);
      final result = await convex.query('grill:getMenuItems', <String, dynamic>{
        'includeInactive': true,
      });
      final List<dynamic> raw = result as List<dynamic>? ?? [];
      await db.setCache(orgSlug, 'menu', raw);
      return raw.map((m) => Produto.fromMap(m as Map<String, dynamic>)).toList();
    } catch (_) {
      final cached = await db.getCache(orgSlug, 'menu');
      final list = cached as List<dynamic>? ?? [];
      return list.map((m) => Produto.fromMap(m as Map<String, dynamic>)).toList();
    }
  }

  Future<void> recarregar() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() => _fetchMenu());
  }

  Future<void> adicionarProduto(Produto produto, {double? estoqueAtual, double? estoqueMinimo, double? custo}) async {
    try {
      final convex = ref.read(convexClientProvider);
      await convex.mutation('grill:createMenuItem', {
        'nome': produto.nome,
        'descricao': produto.descricao,
        'preco': produto.preco,
        'categoria': produto.categoria,
        'imageUrl': produto.imageUrl,
        if (estoqueAtual != null) 'estoqueAtual': estoqueAtual,
        if (estoqueMinimo != null) 'estoqueMinimo': estoqueMinimo,
        if (custo != null) 'custo': custo,
      });
      await recarregar();
      ref.invalidate(grillMenuCategoriesProvider);
    } catch (e) {
      rethrow;
    }
  }

  Future<void> removerProduto(String id) async {
    try {
      final convex = ref.read(convexClientProvider);
      await convex.mutation('grill:removeMenuItem', {'id': id});
      await recarregar();
    } catch (e) {
      rethrow;
    }
  }

  Future<void> editarProduto(Produto produtoEditado) async {
    try {
      final convex = ref.read(convexClientProvider);
      await convex.mutation('grill:updateMenuItem', {
        'id': produtoEditado.id,
        'nome': produtoEditado.nome,
        'descricao': produtoEditado.descricao,
        'preco': produtoEditado.preco,
        'categoria': produtoEditado.categoria,
        'imageUrl': produtoEditado.imageUrl,
        'ativo': produtoEditado.ativo,
      });
      await recarregar();
    } catch (e) {
      rethrow;
    }
  }

  Future<void> setProdutoAtivo(String id, bool ativo) async {
    final current = state.valueOrNull?.where((p) => p.id == id).firstOrNull;
    if (current == null) return;
    await editarProduto(current.copyWith(ativo: ativo));
  }

  Future<void> toggleProdutoAtivo(String id) async {
    try {
      final convex = ref.read(convexClientProvider);
      await convex.mutation('grill:toggleMenuItemStatus', {'id': id});
      await recarregar();
    } catch (e) {
      rethrow;
    }
  }
}

class GrillCategoria {
  final String id;
  final String nome;

  GrillCategoria({required this.id, required this.nome});

  factory GrillCategoria.fromMap(Map<String, dynamic> map) {
    return GrillCategoria(
      id: map['_id'] as String? ?? '',
      nome: map['nome'] as String? ?? '',
    );
  }
}

// ─── Provider de categorias ────────────────────────────────────────────────────
final grillMenuCategoriesProvider = FutureProvider.autoDispose<List<GrillCategoria>>((ref) async {
  try {
    final orgSlug = await ref.read(grillOrgSlugProvider.future);
    if (orgSlug == null) return [];
    final convex = ref.read(convexClientProvider);
    final result = await convex.query('grill:getMenuCategories', <String, dynamic>{});
    final List<dynamic> raw = result as List<dynamic>? ?? [];
    return raw.map((m) => GrillCategoria.fromMap(m as Map<String, dynamic>)).toList();
  } catch (e) {
    return [];
  }
});

class GrillCategoryNotifier {
  final Ref ref;
  GrillCategoryNotifier(this.ref);

  Future<void> createCategory(String nome) async {
    final convex = ref.read(convexClientProvider);
    await convex.query('grill:createMenuCategory', {'nome': nome});
    ref.invalidate(grillMenuCategoriesProvider);
  }

  Future<void> updateCategory(String id, String nome) async {
    final convex = ref.read(convexClientProvider);
    await convex.query('grill:updateMenuCategory', {'id': id, 'nome': nome});
    ref.invalidate(grillMenuCategoriesProvider);
    // As items' category name might have changed, also invalidate menu provider
    ref.invalidate(grillMenuProvider);
  }

  Future<void> removeCategory(String id) async {
    final convex = ref.read(convexClientProvider);
    await convex.query('grill:removeMenuCategory', {'id': id});
    ref.invalidate(grillMenuCategoriesProvider);
  }
}

final grillCategoryNotifierProvider = Provider((ref) => GrillCategoryNotifier(ref));

final grillMenuProvider = AsyncNotifierProvider<GrillMenuNotifier, List<Produto>>(() {
  return GrillMenuNotifier();
});
