import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../../../core/network/convex_client.dart';
import '../../alinhamento/data/alinhamento_repository.dart' show mesSelecionadoPlannerProvider;
import 'categoria_financeira.dart';
import 'saida.dart';

/// Acesso às rotas `financeiro:*` do backend (Convex-emulado).
class FinanceiroRepository {
  final ConvexClient _client;
  FinanceiroRepository(this._client);

  Future<SaidasPayload> listSaidas({String? mes}) async {
    final res = Map<String, dynamic>.from(
      await _client.query('financeiro:listSaidas', {if (mes != null && mes.isNotEmpty) 'mes': mes}) as Map,
    );
    final saidas = ((res['saidas'] as List?) ?? const [])
        .map((e) => Saida.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    return SaidasPayload(saidas, ResumoSaidas.fromJson(Map<String, dynamic>.from(res['resumo'] as Map)));
  }

  Future<SaidaDetalhe> getSaida(String id) async {
    final res = Map<String, dynamic>.from(await _client.query('financeiro:getSaida', {'id': id}) as Map);
    return SaidaDetalhe(
      Saida.fromJson(Map<String, dynamic>.from(res['saida'] as Map)),
      ((res['pagamentos'] as List?) ?? const [])
          .map((e) => Pagamento.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      ((res['historico'] as List?) ?? const [])
          .map((e) => EventoHistorico.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
    );
  }

  Future<String> createSaida(Map<String, dynamic> data) async {
    final res = await _client.mutation('financeiro:createSaida', data);
    return (res as Map)['_id'] as String;
  }

  Future<void> updateSaida(String id, Map<String, dynamic> data) =>
      _client.mutation('financeiro:updateSaida', {...data, 'id': id});

  Future<void> removeSaida(String id) => _client.mutation('financeiro:removeSaida', {'id': id});

  Future<void> registrarPagamento(
    String id, {
    double? valor,
    DateTime? pagoEm,
    String? observacao,
    String? contaId,
    String? contaNome,
    String? formaPagamento,
  }) =>
      _client.mutation('financeiro:registrarPagamento', {
        'id': id,
        'valor': ?valor,
        if (pagoEm != null) 'pagoEm': toApiDate(pagoEm),
        if (observacao != null && observacao.trim().isNotEmpty) 'observacao': observacao.trim(),
        if (contaId != null && contaId.isNotEmpty) 'contaId': contaId,
        if (contaNome != null && contaNome.isNotEmpty) 'contaNome': contaNome,
        if (formaPagamento != null && formaPagamento.isNotEmpty) 'formaPagamento': formaPagamento,
      });

  Future<void> estornarPagamento(String paymentId) =>
      _client.mutation('financeiro:estornarPagamento', {'paymentId': paymentId});

  Future<String> createEntrada(Map<String, dynamic> data) async {
    final res = await _client.mutation('financeiro:createEntrada', data);
    return (res as Map)['_id'] as String;
  }

  Future<void> updateEntrada(String id, Map<String, dynamic> data) =>
      _client.mutation('financeiro:updateEntrada', {...data, 'id': id});

  Future<void> removeEntrada(String id) =>
      _client.mutation('financeiro:removeEntrada', {'id': id});

  Future<Map<String, dynamic>> listEntradas({String? mes}) async =>
      Map<String, dynamic>.from(await _client.query('financeiro:listEntradas', {'mes': ?mes}) as Map);

  /// Envia o boleto (PDF/imagem) para `/api/convex_upload` e devolve o storageId.
  Future<String> uploadArquivo(Uint8List bytes, String fileName) async {
    final postUrl = await _client.mutation('auth:generateUploadUrl', {});
    final ext = fileName.split('.').last.toLowerCase();
    final contentType = switch (ext) {
      'pdf' => 'application/pdf',
      'png' => 'image/png',
      'webp' => 'image/webp',
      _ => 'image/jpeg',
    };
    final response = await http.post(
      Uri.parse(postUrl as String),
      headers: {'Content-Type': contentType},
      body: bytes,
    );
    if (response.statusCode != 200) {
      throw Exception('Erro ao enviar arquivo ao servidor.');
    }
    return jsonDecode(response.body)['storageId'] as String;
  }

  Future<String?> arquivoUrl(String storageId) async {
    final url = await _client.query('files:getUrl', {'storageId': storageId});
    return url as String?;
  }

  // ── Categorias & Subcategorias ──────────────────────────────────────────

  Future<List<CategoriaFinanceira>> listCategorias({String? mes}) async {
    final res = Map<String, dynamic>.from(await _client.query('financeiro:listCategorias', {'mes': ?mes}) as Map);
    final list = ((res['categorias'] as List?) ?? const [])
        .map((e) => CategoriaFinanceira.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    return list;
  }

  Future<String> createCategoria(Map<String, dynamic> data) async {
    final res = await _client.mutation('financeiro:createCategoria', data);
    return (res as Map)['_id'] as String;
  }

  Future<void> updateCategoria(String id, Map<String, dynamic> data) =>
      _client.mutation('financeiro:updateCategoria', {...data, 'id': id});

  Future<void> deleteCategoria(String id) =>
      _client.mutation('financeiro:deleteCategoria', {'id': id});

  Future<String> createSubcategoria(Map<String, dynamic> data) async {
    final res = await _client.mutation('financeiro:createSubcategoria', data);
    return (res as Map)['_id'] as String;
  }

  Future<void> updateSubcategoria(String id, Map<String, dynamic> data) =>
      _client.mutation('financeiro:updateSubcategoria', {...data, 'id': id});

  Future<void> deleteSubcategoria(String id) =>
      _client.mutation('financeiro:deleteSubcategoria', {'id': id});

  Future<void> reseedCategorias() =>
      _client.mutation('financeiro:reseedCategorias', {});

  Future<MediaGastosPayload> mediaGastos() async {
    try {
      final res = Map<String, dynamic>.from(await _client.query('financeiro:mediaGastos', {}) as Map);
      return MediaGastosPayload.fromJson(res);
    } catch (_) {
      // Fallback local caso o endpoint ainda não esteja publicado na VPS
      final payload = await listSaidas();
      final pagas = payload.saidas.where((s) => s.pagoEsteMes || s.quitado).toList();
      final catMap = <String, double>{};
      final subMap = <String, ({String cat, double total})>{};
      double total = 0;
      for (final s in pagas) {
        total += s.valorMensal;
        catMap[s.categoria] = (catMap[s.categoria] ?? 0) + s.valorMensal;
        final sub = (s.subcategoria ?? '').trim();
        if (sub.isNotEmpty) {
          final prev = subMap[sub];
          subMap[sub] = (cat: s.categoria, total: (prev?.total ?? 0) + s.valorMensal);
        }
      }
      final categorias = catMap.entries
          .map((e) => MediaGastoItem(
                nome: e.key,
                categoria: e.key,
                totalHistorico: e.value,
                mesesComGasto: 1,
                mediaMensal: e.value,
                mediaQuandoGasta: e.value,
                maiorMes: e.value,
              ))
          .toList()
        ..sort((a, b) => b.mediaMensal.compareTo(a.mediaMensal));
      final subcategorias = subMap.entries
          .map((e) => MediaGastoItem(
                nome: e.key,
                categoria: e.value.cat,
                totalHistorico: e.value.total,
                mesesComGasto: 1,
                mediaMensal: e.value.total,
                mediaQuandoGasta: e.value.total,
                maiorMes: e.value.total,
              ))
          .toList()
        ..sort((a, b) => b.mediaMensal.compareTo(a.mediaMensal));
      return MediaGastosPayload(
        mesesAnalisados: pagas.isEmpty ? 0 : 1,
        mesesLista: const [],
        totalHistoricoGeral: total,
        mediaMensalTotal: total,
        categorias: categorias,
        subcategorias: subcategorias,
      );
    }
  }
}

class MediaGastoItem {
  final String nome;
  final String categoria;
  final double totalHistorico;
  final int mesesComGasto;
  final double mediaMensal;
  final double mediaQuandoGasta;
  final double maiorMes;

  const MediaGastoItem({
    required this.nome,
    required this.categoria,
    required this.totalHistorico,
    required this.mesesComGasto,
    required this.mediaMensal,
    required this.mediaQuandoGasta,
    required this.maiorMes,
  });

  factory MediaGastoItem.fromJson(Map<String, dynamic> j, {bool isSub = false}) => MediaGastoItem(
        nome: (isSub ? j['subcategoria'] : j['categoria']) as String? ?? 'Outros',
        categoria: (j['categoria'] as String?) ?? 'Outros',
        totalHistorico: (j['totalHistorico'] as num?)?.toDouble() ?? 0,
        mesesComGasto: (j['mesesComGasto'] as num?)?.toInt() ?? 0,
        mediaMensal: (j['mediaMensal'] as num?)?.toDouble() ?? 0,
        mediaQuandoGasta: (j['mediaQuandoGasta'] as num?)?.toDouble() ?? 0,
        maiorMes: (j['maiorMes'] as num?)?.toDouble() ?? 0,
      );
}

class MediaGastosPayload {
  final int mesesAnalisados;
  final List<String> mesesLista;
  final double totalHistoricoGeral;
  final double mediaMensalTotal;
  final List<MediaGastoItem> categorias;
  final List<MediaGastoItem> subcategorias;

  const MediaGastosPayload({
    required this.mesesAnalisados,
    required this.mesesLista,
    required this.totalHistoricoGeral,
    required this.mediaMensalTotal,
    required this.categorias,
    required this.subcategorias,
  });

  factory MediaGastosPayload.fromJson(Map<String, dynamic> j) => MediaGastosPayload(
        mesesAnalisados: (j['mesesAnalisados'] as num?)?.toInt() ?? 0,
        mesesLista: ((j['mesesLista'] as List?) ?? const []).map((e) => e.toString()).toList(),
        totalHistoricoGeral: (j['totalHistoricoGeral'] as num?)?.toDouble() ?? 0,
        mediaMensalTotal: (j['mediaMensalTotal'] as num?)?.toDouble() ?? 0,
        categorias: ((j['categorias'] as List?) ?? const [])
            .map((e) => MediaGastoItem.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        subcategorias: ((j['subcategorias'] as List?) ?? const [])
            .map((e) => MediaGastoItem.fromJson(Map<String, dynamic>.from(e as Map), isSub: true))
            .toList(),
      );
}

final financeiroRepositoryProvider = Provider<FinanceiroRepository>((ref) {
  return FinanceiroRepository(ref.watch(convexClientProvider));
});

final mediaGastosProvider = FutureProvider.autoDispose<MediaGastosPayload>((ref) {
  return ref.watch(financeiroRepositoryProvider).mediaGastos();
});

final saidasProvider = FutureProvider.autoDispose<SaidasPayload>((ref) {
  final mes = ref.watch(mesSelecionadoPlannerProvider);
  return ref.watch(financeiroRepositoryProvider).listSaidas(mes: mes);
});

final saidaDetalheProvider = FutureProvider.autoDispose.family<SaidaDetalhe, String>((ref, id) {
  return ref.watch(financeiroRepositoryProvider).getSaida(id);
});

final categoriasFinanceirasProvider = FutureProvider.autoDispose<List<CategoriaFinanceira>>((ref) {
  return ref.watch(financeiroRepositoryProvider).listCategorias();
});
