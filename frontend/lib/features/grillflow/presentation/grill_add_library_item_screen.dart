import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/widgets/flow_app_bar_title.dart';
import '../data/grill_item_library.dart';
import 'grill_theme.dart';
import 'providers/grill_menu_provider.dart';
import 'widgets/grill_page_scaffold.dart';
import 'widgets/grill_product_image.dart';

class GrillAddLibraryItemScreen extends ConsumerStatefulWidget {
  final String libraryItemId;

  const GrillAddLibraryItemScreen({super.key, required this.libraryItemId});

  @override
  ConsumerState<GrillAddLibraryItemScreen> createState() => _GrillAddLibraryItemScreenState();
}

class _GrillAddLibraryItemScreenState extends ConsumerState<GrillAddLibraryItemScreen> {
  final _formKey = GlobalKey<FormState>();
  final _precoController = TextEditingController();
  final _custoController = TextEditingController();
  final _estoqueController = TextEditingController();
  final _estoqueMinController = TextEditingController();
  bool _saving = false;

  GrillLibraryItem? get _item => GrillLibraryItem.findById(widget.libraryItemId);

  @override
  void dispose() {
    _precoController.dispose();
    _custoController.dispose();
    _estoqueController.dispose();
    _estoqueMinController.dispose();
    super.dispose();
  }

  double? _optionalNumber(TextEditingController controller) {
    final text = controller.text.trim();
    if (text.isEmpty) return null;
    return double.tryParse(text.replaceAll(',', '.'));
  }

  Future<void> _save(GrillLibraryItem item) async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _saving = true);
    try {
      final preco = double.tryParse(_precoController.text.replaceAll(',', '.')) ?? 0;
      final produto = Produto(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        nome: item.nome,
        descricao: item.descricao,
        preco: preco,
        categoria: item.categoria,
        imageUrl: item.imageUrl,
      );

      await ref.read(grillMenuProvider.notifier).adicionarProduto(
            produto,
            estoqueAtual: _optionalNumber(_estoqueController),
            estoqueMinimo: _optionalNumber(_estoqueMinController),
            custo: _optionalNumber(_custoController),
          );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${item.nome} adicionado ao cardápio!')),
      );
      context.pop();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erro: $e')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final item = _item;
    if (item == null) {
      return GrillPageScaffold(
        appBar: AppBar(
          leading: IconButton(icon: const Icon(Icons.arrow_back, color: Colors.white), onPressed: () => context.pop()),
          title: const Text('Item não encontrado', style: TextStyle(color: Colors.white)),
        ),
        body: const Center(child: Text('Item da biblioteca não encontrado.', style: TextStyle(color: Colors.white70))),
      );
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close, color: Colors.white),
          onPressed: () => context.pop(),
        ),
        title: FlowAppBarTitle(
          title: 'Adicionar ao Cardápio',
          icon: Icons.add_shopping_cart_rounded,
          gradientColors: [grillPrimary(context), grillSecondary(context)],
        ),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(24),
                child: SizedBox(
                  height: 220,
                  child: GrillProductImage(imageUrl: item.imageUrl),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                item.nome,
                style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: grillPrimary(context).withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: grillPrimary(context).withValues(alpha: 0.35)),
                ),
                child: Text(
                  item.categoria,
                  style: TextStyle(color: grillPrimary(context), fontWeight: FontWeight.w600, fontSize: 12),
                ),
              ),
              if (item.descricao.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(item.descricao, style: const TextStyle(color: Colors.white60, height: 1.4)),
              ],
              const SizedBox(height: 28),
              _field(
                label: 'Preço de venda (R\$) *',
                controller: _precoController,
                icon: Icons.attach_money,
                required: true,
              ),
              const SizedBox(height: 16),
              _field(
                label: 'Custo (R\$) — opcional',
                controller: _custoController,
                icon: Icons.money_off,
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: _field(
                      label: 'Estoque inicial — opcional',
                      controller: _estoqueController,
                      icon: Icons.inventory_2_outlined,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _field(
                      label: 'Estoque mínimo — opcional',
                      controller: _estoqueMinController,
                      icon: Icons.warning_amber_outlined,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 32),
              ElevatedButton(
                onPressed: _saving ? null : () => _save(item),
                style: ElevatedButton.styleFrom(
                  backgroundColor: grillPrimary(context),
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
                child: _saving
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Text(
                        'Adicionar ao cardápio',
                        style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _field({
    required String label,
    required TextEditingController controller,
    required IconData icon,
    bool required = false,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: Colors.white70, fontSize: 14, fontWeight: FontWeight.w500)),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
            child: TextFormField(
              controller: controller,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              style: const TextStyle(color: Colors.white),
              validator: required
                  ? (value) {
                      if (value == null || value.trim().isEmpty) return 'Informe o preço';
                      if (double.tryParse(value.replaceAll(',', '.')) == null) return 'Valor inválido';
                      return null;
                    }
                  : null,
              decoration: InputDecoration(
                prefixIcon: Icon(icon, color: Colors.white38),
                filled: true,
                fillColor: const Color(0xFF09090B).withValues(alpha: 0.8),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: const BorderSide(color: Color(0xFF1F2937)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: const BorderSide(color: Color(0xFF1F2937)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide(color: grillPrimary(context), width: 1.5),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
