import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/grill_access.dart';
import '../../data/models/mesa_model.dart';
import '../grill_theme.dart';
import '../providers/grill_pdv_provider.dart';
import 'grill_caixa_closed_banner.dart';
import 'grill_kitchen_print_preview.dart';
import 'grill_product_image.dart';

final _currency = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');
final _time = DateFormat('HH:mm');

/// Lista a comanda agrupada por pedidos (rodadas).
class GrillComandaPedidosList extends ConsumerWidget {
  const GrillComandaPedidosList({super.key, required this.mesa});

  final MesaModel mesa;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pedidos = mesa.pedidos;
    if (pedidos.isEmpty) {
      return Center(
        child: Text(
          'Nenhum pedido ainda.\nToque em Adicionar Item.',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.white.withValues(alpha: 0.45), height: 1.5),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      itemCount: pedidos.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final pedido = pedidos[index];
        final numero = index + 1;
        return _PedidoCard(
          mesa: mesa,
          pedido: pedido,
          pedidoNumero: numero,
        );
      },
    );
  }
}

class _PedidoCard extends ConsumerWidget {
  const _PedidoCard({
    required this.mesa,
    required this.pedido,
    required this.pedidoNumero,
  });

  final MesaModel mesa;
  final PedidoMesa pedido;
  final int pedidoNumero;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final primary = grillPrimary(context);
    return Material(
      color: Colors.white.withValues(alpha: 0.04),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => showPedidoDetailSheet(
          context: context,
          mesa: mesa,
          pedido: pedido,
          pedidoNumero: pedidoNumero,
        ),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: primary.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'Pedido #$pedidoNumero',
                      style: TextStyle(
                        color: primary,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    _time.format(pedido.createdAt.toLocal()),
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 12),
                  ),
                  const Spacer(),
                  Text(
                    _currency.format(pedido.total),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(Icons.chevron_right, color: Colors.white.withValues(alpha: 0.35), size: 18),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                pedido.itens
                    .map((i) => '${i.quantidade}x ${i.descricao}')
                    .join(' · '),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: Colors.white.withValues(alpha: 0.72), fontSize: 13, height: 1.35),
              ),
              const SizedBox(height: 8),
              Text(
                '${pedido.quantidadeItens} item(ns)',
                style: TextStyle(color: Colors.white.withValues(alpha: 0.4), fontSize: 11),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> showPedidoDetailSheet({
  required BuildContext context,
  required MesaModel mesa,
  required PedidoMesa pedido,
  required int pedidoNumero,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: false,
    backgroundColor: const Color(0xFF0E1016),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) => _PedidoDetailSheet(
      mesa: mesa,
      pedido: pedido,
      pedidoNumero: pedidoNumero,
    ),
  );
}

class _PedidoDetailSheet extends ConsumerStatefulWidget {
  const _PedidoDetailSheet({
    required this.mesa,
    required this.pedido,
    required this.pedidoNumero,
  });

  final MesaModel mesa;
  final PedidoMesa pedido;
  final int pedidoNumero;

  @override
  ConsumerState<_PedidoDetailSheet> createState() => _PedidoDetailSheetState();
}

class _PedidoDetailSheetState extends ConsumerState<_PedidoDetailSheet> {
  bool _printing = false;
  bool _removing = false;

  /// Pedido atualizado pelo provider; muda quando um item é removido.
  PedidoMesa get _pedido {
    for (final mesa in ref.read(grillPdvProvider).valueOrNull?.mesas ?? const <MesaModel>[]) {
      if (mesa.numero != widget.mesa.numero) continue;
      for (final pedido in mesa.pedidos) {
        if (pedido.id == widget.pedido.id) return pedido;
      }
    }
    return widget.pedido;
  }

  Future<void> _removerUnidade(ItemComanda item) async {
    if (!ref.read(grillCaixaIsOpenProvider)) {
      // O aviso ficaria escondido atrás da folha, por isso ela fecha junto.
      showGrillCaixaFechadoSnackBar(context, showOpenAction: false);
      Navigator.pop(context);
      return;
    }

    final confirmado = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remover item'),
        content: Text('Remover 1x ${item.descricao}?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Remover')),
        ],
      ),
    );
    if (confirmado != true || !mounted) return;

    final pedido = _pedido;
    final ultimaUnidade = pedido.itens.length == 1 && pedido.itens.first.quantidade <= 1;

    setState(() => _removing = true);
    try {
      await ref.read(grillPdvProvider.notifier).removerItemMesa(
            widget.mesa.numero,
            item.descricao,
            item.valorUnitario,
            lineId: item.lineId,
          );
      if (mounted && ultimaUnidade) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao remover: $e')),
        );
        Navigator.pop(context);
      }
    } finally {
      if (mounted) setState(() => _removing = false);
    }
  }

  Future<void> _printKitchen() async {
    final pedido = _pedido;
    final preview = await showKitchenPrintPreviewForPedido(
      context: context,
      mesa: widget.mesa,
      pedido: pedido,
      pedidoNumero: widget.pedidoNumero,
    );
    if (!mounted || preview.action != KitchenPrintPreviewAction.print) return;

    setState(() => _printing = true);
    try {
      await ref.read(grillPdvProvider.notifier).imprimirPedidoCozinha(
            mesa: widget.mesa,
            pedido: pedido,
            pedidoNumero: widget.pedidoNumero,
          );
      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pedido enviado à impressora da cozinha')),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao imprimir: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _printing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final primary = grillPrimary(context);
    final bottom = MediaQuery.viewPaddingOf(context).bottom;
    ref.watch(grillPdvProvider);
    final pedido = _pedido;
    // Só o caixa remove item já enviado à cozinha.
    final podeRemover = !ref.watch(grillGarcomModeProvider);

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 12, 16, 16 + bottom),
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
          const SizedBox(height: 14),
          Text(
            'Pedido #${widget.pedidoNumero}',
            style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(
            '${_time.format(pedido.createdAt.toLocal())} · ${_currency.format(pedido.total)}',
            style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 13),
          ),
          const SizedBox(height: 16),
          ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.45,
            ),
            child: ListView.separated(
              shrinkWrap: true,
              itemCount: pedido.itens.length,
              separatorBuilder: (_, _) => Divider(color: Colors.white.withValues(alpha: 0.06)),
              itemBuilder: (context, index) {
                final item = pedido.itens[index];
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: SizedBox(
                          width: 40,
                          height: 40,
                          child: GrillProductImage(imageUrl: item.imageUrl, fit: BoxFit.cover),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${item.quantidade}x ${item.descricao}',
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                            ),
                            if (item.observacao != null)
                              Text(
                                item.observacao!,
                                style: TextStyle(color: Colors.white.withValues(alpha: 0.45), fontSize: 12),
                              ),
                          ],
                        ),
                      ),
                      Text(
                        _currency.format(item.subtotal),
                        style: const TextStyle(color: Colors.white70, fontSize: 13),
                      ),
                      if (podeRemover)
                        IconButton(
                          tooltip: 'Remover 1 unidade',
                          visualDensity: VisualDensity.compact,
                          onPressed: _removing ? null : () => _removerUnidade(item),
                          icon: const Icon(Icons.remove_circle_outline, color: Colors.redAccent, size: 20),
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 48,
            child: ElevatedButton.icon(
              onPressed: _printing ? null : _printKitchen,
              style: ElevatedButton.styleFrom(
                backgroundColor: primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              icon: _printing
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Icon(Icons.print_outlined),
              label: const Text('Imprimir cozinha', style: TextStyle(fontWeight: FontWeight.w700)),
            ),
          ),
        ],
      ),
    );
  }
}

/// Helper: abre a tela dedicada de novo pedido.
void openGrillAddOrderScreen(BuildContext context, int mesaNumero) {
  context.push('/grillflow/mesas/$mesaNumero/adicionar');
}
