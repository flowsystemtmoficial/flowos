import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config/app_config.dart';
import '../../../core/widgets/flow_header.dart';
import '../../../../core/network/convex_client.dart';
import 'providers/grill_menu_provider.dart';

const _kTextSec = Color(0xFFC5C6C7);

class GrillStockScreen extends ConsumerWidget {
  const GrillStockScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final menuAsync = ref.watch(grillMenuProvider);
    final primary = ref.watch(appConfigProvider).primaryColor;

    return Scaffold(
      backgroundColor: const Color(0xFF0B0C10),
      appBar: FlowHeader(
        title: 'Estoque',
        icon: Icons.inventory_2_outlined,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white70),
          onPressed: () => context.pop(),
        ),
      ),
      body: menuAsync.when(
        data: (produtos) {
          final lowStock = produtos.where((p) => p.estoqueMinimo > 0 && p.estoqueAtual <= p.estoqueMinimo).toList();
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (lowStock.isNotEmpty) ...[
                const Text('Alertas estoque mínimo', style: TextStyle(color: Colors.orange, fontWeight: FontWeight.bold)),
                ...lowStock.map((p) => ListTile(
                      title: Text(p.nome, style: const TextStyle(color: Colors.white)),
                      subtitle: Text('Atual: ${p.estoqueAtual} / Mín: ${p.estoqueMinimo}', style: const TextStyle(color: Colors.orange)),
                    )),
                const Divider(color: Colors.white12),
              ],
              const Text('Todos os produtos', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
              ...produtos.map((p) => ListTile(
                    title: Text(p.nome, style: const TextStyle(color: Colors.white)),
                    subtitle: Text('Estoque: ${p.estoqueAtual} · Custo: R\$ ${p.custo.toStringAsFixed(2)}',
                        style: const TextStyle(color: _kTextSec, fontSize: 12)),
                    trailing: IconButton(
                      icon: Icon(Icons.edit, color: primary),
                      onPressed: () => _adjustStock(context, ref, p.id, p.nome),
                    ),
                  )),
            ],
          );
        },
        loading: () => Center(child: CircularProgressIndicator(color: primary)),
        error: (e, _) => Center(child: Text('$e')),
      ),
    );
  }

  Future<void> _adjustStock(BuildContext context, WidgetRef ref, String menuItemId, String name) async {
    final qtyCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1F2833),
        title: Text('Ajuste: $name', style: const TextStyle(color: Colors.white, fontSize: 16)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: qtyCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
              style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(labelText: 'Quantidade (+/-)', labelStyle: TextStyle(color: _kTextSec)),
            ),
            TextField(
              controller: notesCtrl,
              style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(labelText: 'Observação', labelStyle: TextStyle(color: _kTextSec)),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Salvar')),
        ],
      ),
    );
    if (ok != true) return;
    final qty = double.tryParse(qtyCtrl.text.replaceAll(',', '.')) ?? 0;
    final convex = ref.read(convexClientProvider);
    await convex.mutation('grill:stock:adjust', {
      'menuItemId': menuItemId,
      'quantity': qty,
      'movementType': 'ajuste',
      'notes': notesCtrl.text,
    });
    ref.invalidate(grillMenuProvider);
  }
}
