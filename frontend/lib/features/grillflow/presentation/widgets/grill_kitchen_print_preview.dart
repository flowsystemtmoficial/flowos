import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/auth/auth_service.dart';
import '../../core/grill_access.dart';
import '../../data/models/mesa_model.dart';
import '../grill_theme.dart';

enum KitchenPrintPreviewAction { print, skip, cancel }

class KitchenPrintPreviewResult {
  final KitchenPrintPreviewAction action;
  const KitchenPrintPreviewResult(this.action);
}

/// Prévia tipográfica do ticket de cozinha antes de enfileirar a impressão.
Future<KitchenPrintPreviewResult> showKitchenPrintPreview({
  required BuildContext context,
  required int mesaNumero,
  required List<Map<String, dynamic>> lines,
  String? waiterName,
  int? pedidoNumero,
  String confirmLabel = 'Lançar e imprimir',
  String skipLabel = 'Só lançar',
  bool allowSkip = true,
}) async {
  final result = await showDialog<KitchenPrintPreviewResult>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => _KitchenPrintPreviewDialog(
      mesaNumero: mesaNumero,
      lines: lines,
      waiterName: waiterName,
      pedidoNumero: pedidoNumero,
      confirmLabel: confirmLabel,
      skipLabel: skipLabel,
      allowSkip: allowSkip,
    ),
  );
  return result ?? const KitchenPrintPreviewResult(KitchenPrintPreviewAction.cancel);
}

Future<KitchenPrintPreviewResult> showKitchenPrintPreviewForPedido({
  required BuildContext context,
  required MesaModel mesa,
  required PedidoMesa pedido,
  required int pedidoNumero,
}) {
  final lines = pedido.itens
      .map((i) => {
            'name': i.descricao,
            'qty': i.quantidade,
            if (i.notaCozinha != null) 'obs': i.notaCozinha,
          })
      .toList();
  return showKitchenPrintPreview(
    context: context,
    mesaNumero: mesa.numero,
    lines: lines,
    waiterName: mesa.garcom,
    pedidoNumero: pedidoNumero,
    confirmLabel: 'Imprimir cozinha',
    allowSkip: false,
  );
}

class _KitchenPrintPreviewDialog extends ConsumerWidget {
  const _KitchenPrintPreviewDialog({
    required this.mesaNumero,
    required this.lines,
    required this.confirmLabel,
    required this.skipLabel,
    required this.allowSkip,
    this.waiterName,
    this.pedidoNumero,
  });

  final int mesaNumero;
  final List<Map<String, dynamic>> lines;
  final String? waiterName;
  final int? pedidoNumero;
  final String confirmLabel;
  final String skipLabel;
  final bool allowSkip;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final primary = grillPrimary(context);
    final user = ref.watch(currentUserProvider);
    final waiter = waiterName?.trim().isNotEmpty == true
        ? waiterName!
        : formatGrillWaiterName(user?.username, email: user?.email);
    final now = DateFormat('dd/MM HH:mm').format(DateTime.now());

    return Dialog(
      backgroundColor: const Color(0xFF12151C),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Prévia — Cozinha',
                style: TextStyle(
                  color: primary,
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.1,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                pedidoNumero != null
                    ? 'Mesa $mesaNumero · Pedido #$pedidoNumero'
                    : 'Mesa $mesaNumero',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '$waiter · $now',
                style: TextStyle(color: Colors.white.withValues(alpha: 0.55), fontSize: 12),
              ),
              const SizedBox(height: 16),
              Flexible(
                child: SingleChildScrollView(
                  child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: DefaultTextStyle(
                  style: const TextStyle(
                    color: Colors.black,
                    fontFamily: 'monospace',
                    fontSize: 13,
                    height: 1.35,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        '*** COZINHA ***',
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14),
                      ),
                      Text(
                        pedidoNumero != null
                            ? 'MESA $mesaNumero  PEDIDO #$pedidoNumero'
                            : 'MESA $mesaNumero',
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      Text('Garçom: $waiter', textAlign: TextAlign.center),
                      Text(now, textAlign: TextAlign.center),
                      const SizedBox(height: 8),
                      const Text('--------------------------------'),
                      ...lines.map((line) {
                        final name = (line['name'] ?? '').toString();
                        final qty = line['qty'] ?? 1;
                        final obs = line['obs']?.toString();
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${qty}x  $name',
                                style: const TextStyle(fontWeight: FontWeight.w800),
                              ),
                              if (obs != null && obs.isNotEmpty)
                                Text('   obs: $obs'),
                            ],
                          ),
                        );
                      }),
                      const Text('--------------------------------'),
                    ],
                  ),
                ),
              ),
                ),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: () => Navigator.pop(
                  context,
                  const KitchenPrintPreviewResult(KitchenPrintPreviewAction.print),
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: primary,
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(48),
                ),
                icon: const Icon(Icons.print_outlined, size: 18),
                label: Text(confirmLabel),
              ),
              if (allowSkip) ...[
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: () => Navigator.pop(
                    context,
                    const KitchenPrintPreviewResult(KitchenPrintPreviewAction.skip),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white70,
                    side: BorderSide(color: Colors.white.withValues(alpha: 0.2)),
                    minimumSize: const Size.fromHeight(48),
                  ),
                  child: Text('$skipLabel (não avisa a cozinha)', textAlign: TextAlign.center),
                ),
              ],
              const SizedBox(height: 4),
              TextButton(
                onPressed: () => Navigator.pop(
                  context,
                  const KitchenPrintPreviewResult(KitchenPrintPreviewAction.cancel),
                ),
                child: Text('Cancelar', style: TextStyle(color: Colors.white.withValues(alpha: 0.6))),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
