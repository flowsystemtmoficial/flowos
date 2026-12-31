import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config/app_config.dart';
import '../../../core/widgets/flow_app_bar_title.dart';
import 'package:flow_os/features/grillflow/core/config/client_config.dart' as grill_config;
import '../core/offline/grill_offline_mappers.dart';
import 'grill_theme.dart';
import 'providers/grill_menu_provider.dart';
import 'providers/grill_pdv_provider.dart';
import 'widgets/grill_caixa_closed_banner.dart';
import 'widgets/grill_kitchen_print_preview.dart';
import 'widgets/grill_offline_banner.dart';
import 'widgets/grill_page_scaffold.dart';
import 'widgets/grill_product_image.dart';

const _kTextSec = Color(0xFFC5C6C7);

/// Minúsculas sem acento, para "coracao" achar "Coração".
String _semAcento(String texto) {
  const com = 'áàâãäéèêëíìîïóòôõöúùûüç';
  const sem = 'aaaaaeeeeiiiiooooouuuuc';
  var out = texto.toLowerCase();
  for (var i = 0; i < com.length; i++) {
    out = out.replaceAll(com[i], sem[i]);
  }
  return out;
}

/// Tela dedicada para montar um novo pedido (rodada) da mesa.
class GrillAddOrderScreen extends ConsumerStatefulWidget {
  final int mesaNumero;

  const GrillAddOrderScreen({super.key, required this.mesaNumero});

  @override
  ConsumerState<GrillAddOrderScreen> createState() => _GrillAddOrderScreenState();
}

class _GrillAddOrderScreenState extends ConsumerState<GrillAddOrderScreen> {
  final Map<String, int> _quantidades = {};
  final Map<String, String> _observacoes = {};
  String _searchQuery = '';
  bool _saving = false;

  void _increment(String id) {
    setState(() => _quantidades[id] = (_quantidades[id] ?? 0) + 1);
  }

  void _decrement(String id) {
    setState(() {
      final qtd = _quantidades[id] ?? 0;
      if (qtd > 0) _quantidades[id] = qtd - 1;
      if ((_quantidades[id] ?? 0) == 0) _observacoes.remove(id);
    });
  }

  Future<void> _confirmarDescarte() async {
    final descartar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF16161C),
        title: const Text('Descartar o pedido?', style: TextStyle(color: Colors.white)),
        content: const Text('Os itens escolhidos ainda não foram lançados.', style: TextStyle(color: _kTextSec)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Continuar pedindo')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Descartar')),
        ],
      ),
    );
    if (descartar == true && mounted) context.pop();
  }

  double _calcularTotal(List<Produto> produtos) {
    var total = 0.0;
    for (final p in produtos) {
      total += p.preco * (_quantidades[p.id] ?? 0);
    }
    return total;
  }

  List<Map<String, dynamic>> _buildItems(List<Produto> produtos) {
    final items = <Map<String, dynamic>>[];
    for (final p in produtos) {
      final qtd = _quantidades[p.id] ?? 0;
      if (qtd <= 0) continue;
      items.add({
        'id': p.id,
        'nome': p.nome,
        'qtd': qtd,
        'preco': p.preco,
        if (p.imageUrl != null && p.imageUrl!.isNotEmpty) 'imageUrl': p.imageUrl,
        if (_observacoes[p.id]?.isNotEmpty == true) 'observacao': _observacoes[p.id],
      });
    }
    return items;
  }

  Future<void> _confirmarPedido(List<Produto> produtos) async {
    if (_saving || !guardGrillCaixaOpen(ref, context)) return;

    final items = _buildItems(produtos);
    if (items.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Selecione ao menos um item.')),
      );
      return;
    }

    final preview = await showKitchenPrintPreview(
      context: context,
      mesaNumero: widget.mesaNumero,
      lines: kitchenLinesFromItems(items),
    );
    if (!mounted) return;
    if (preview.action == KitchenPrintPreviewAction.cancel) return;

    setState(() => _saving = true);
    try {
      await ref.read(grillPdvProvider.notifier).adicionarItensMesa(
            widget.mesaNumero,
            items,
            printKitchen: preview.action == KitchenPrintPreviewAction.print,
          );
      if (!mounted) return;
      context.pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            preview.action == KitchenPrintPreviewAction.print
                ? 'Pedido lançado e enviado para a fila da cozinha'
                : 'Pedido lançado na mesa',
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao adicionar pedido: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final produtos = (ref.watch(grillMenuProvider).valueOrNull ?? [])
        .where((p) => p.aVenda)
        .toList();
    // Ordem escolhida no cadastro de categorias (vazia sem rede: alfabética).
    final ordem = <String, int>{};
    for (final c in ref.watch(grillMenuCategoriesProvider).valueOrNull ?? const <GrillCategoria>[]) {
      ordem.putIfAbsent(c.nome.trim().toLowerCase(), () => ordem.length);
    }
    final total = _calcularTotal(produtos);
    final config = ref.watch(appConfigProvider);
    final primary = config.primaryColor;
    final secondary = grill_config.ClientConfig.isCustomClient
        ? grill_config.ClientConfig.secondaryColor
        : kGrillAmbarFallback;
    final selecionados = produtos.where((p) => (_quantidades[p.id] ?? 0) > 0).toList();
    final bottomPad = MediaQuery.viewPaddingOf(context).bottom;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: Colors.black,
        systemNavigationBarContrastEnforced: false,
        systemNavigationBarIconBrightness: Brightness.light,
        statusBarIconBrightness: Brightness.light,
      ),
      child: PopScope(
        canPop: selecionados.isEmpty,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _confirmarDescarte();
        },
        child: GrillPageScaffold(
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back, color: Colors.white),
            onPressed: () => Navigator.maybePop(context),
          ),
          title: FlowAppBarTitle(
            title: 'Novo pedido · Mesa ${widget.mesaNumero}',
            icon: Icons.add_shopping_cart,
            gradientColors: [primary, secondary],
          ),
        ),
        body: Column(
          children: [
            const GrillOfflineBanner(compact: true),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: TextField(
                onChanged: (value) => setState(() => _searchQuery = _semAcento(value.trim())),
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
            Expanded(
              child: Builder(
                builder: (context) {
                  final filtered = produtos
                      .where((p) => _semAcento(p.nome).contains(_searchQuery))
                      .toList();
                  final grouped = <String, List<Produto>>{};
                  for (final p in filtered) {
                    final cat = p.categoria.isNotEmpty ? p.categoria : 'Sem Categoria';
                    grouped.putIfAbsent(cat, () => []).add(p);
                  }
                  // Espetinhos primeiro, como no PDV.
                  final categorias = grouped.keys.toList()
                    ..sort((a, b) {
                      int rank(String c) => c.toLowerCase().startsWith('espetinho') ? 0 : 1;
                      int posicao(String c) => ordem[c.trim().toLowerCase()] ?? ordem.length;
                      var diferenca = rank(a).compareTo(rank(b));
                      if (diferenca == 0) diferenca = posicao(a).compareTo(posicao(b));
                      return diferenca != 0 ? diferenca : a.compareTo(b);
                    });
                  if (categorias.isEmpty) {
                    return const Center(
                      child: Text('Nenhum produto no cardápio', style: TextStyle(color: Colors.white54)),
                    );
                  }
                  return ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                    itemCount: categorias.length,
                    itemBuilder: (context, index) {
                      final categoria = categorias[index];
                      final itens = grouped[categoria]!;
                      return Theme(
                        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                        child: ExpansionTile(
                          // Chave diferente na busca: os resultados já nascem abertos.
                          key: ValueKey('${_searchQuery.isEmpty ? 'nav' : 'busca'}:$categoria'),
                          initiallyExpanded: _searchQuery.isNotEmpty || index == 0,
                          iconColor: primary,
                          collapsedIconColor: _kTextSec,
                          title: Text(
                            categoria,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 17,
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
                                      children: [
                                        ClipRRect(
                                          borderRadius: BorderRadius.circular(12),
                                          child: SizedBox(
                                            width: 56,
                                            height: 56,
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
                                                  fontSize: 15,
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
                                        IconButton(
                                          onPressed: () => _decrement(p.id),
                                          icon: Icon(Icons.remove_circle_outline, color: primary),
                                        ),
                                        Text(
                                          '$qtd',
                                          style: TextStyle(
                                            color: selected ? primary : Colors.white,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        IconButton(
                                          onPressed: () => _increment(p.id),
                                          icon: Icon(Icons.add_circle_outline, color: primary),
                                        ),
                                      ],
                                    ),
                                    if (qtd > 0)
                                      Padding(
                                        padding: const EdgeInsets.only(top: 8),
                                        child: TextFormField(
                                          key: ValueKey('obs:${p.id}'),
                                          initialValue: _observacoes[p.id],
                                          onChanged: (v) => _observacoes[p.id] = v,
                                          style: const TextStyle(color: Colors.white, fontSize: 13),
                                          decoration: InputDecoration(
                                            hintText: 'Observação (ex: sem cebola)',
                                            hintStyle: TextStyle(
                                              color: _kTextSec.withValues(alpha: 0.5),
                                              fontSize: 12,
                                            ),
                                            isDense: true,
                                            filled: true,
                                            fillColor: const Color(0xFF1A1D24),
                                            border: OutlineInputBorder(
                                              borderRadius: BorderRadius.circular(8),
                                              borderSide: BorderSide.none,
                                            ),
                                            contentPadding: const EdgeInsets.symmetric(
                                              horizontal: 10,
                                              vertical: 8,
                                            ),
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
                },
              ),
            ),
            if (selecionados.isNotEmpty)
              Container(
                height: 52,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                color: primary.withValues(alpha: 0.06),
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: selecionados.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (context, index) {
                    final p = selecionados[index];
                    return Container(
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: primary.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Text(
                        '${_quantidades[p.id]}x ${p.nome}',
                        style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600),
                      ),
                    );
                  },
                ),
              ),
            Container(
              padding: EdgeInsets.fromLTRB(16, 12, 16, 12 + bottomPad),
              decoration: BoxDecoration(
                color: const Color(0xFF09090B),
                border: Border(top: BorderSide(color: primary.withValues(alpha: 0.25))),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Total do pedido', style: TextStyle(color: _kTextSec, fontSize: 13)),
                        Text(
                          'R\$ ${total.toStringAsFixed(2).replaceAll('.', ',')}',
                          style: TextStyle(
                            color: primary,
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                  ElevatedButton(
                    onPressed: total > 0 && !_saving ? () => _confirmarPedido(produtos) : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primary,
                      disabledBackgroundColor: primary.withValues(alpha: 0.3),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: _saving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : const Text('Confirmar', style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      ),
    );
  }
}
