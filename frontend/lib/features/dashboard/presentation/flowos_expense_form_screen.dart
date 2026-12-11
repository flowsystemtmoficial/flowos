import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/flow_background.dart';
import '../../../core/widgets/flow_app_bar_title.dart';
import '../../../core/network/convex_client.dart';

class FlowOSExpenseFormScreen extends ConsumerStatefulWidget {
  final Map<String, dynamic>? expense;
  final String? productId;

  const FlowOSExpenseFormScreen({
    super.key,
    this.expense,
    this.productId,
  });

  @override
  ConsumerState<FlowOSExpenseFormScreen> createState() => _FlowOSExpenseFormScreenState();
}

class _FlowOSExpenseFormScreenState extends ConsumerState<FlowOSExpenseFormScreen> {
  late final TextEditingController _descController;
  late final TextEditingController _amountController;
  late final TextEditingController _quantityController;
  late bool _isRecurring;
  late String _category;
  late String _metric;
  bool _isLoading = false;

  bool get _isEditing => widget.expense != null;

  @override
  void initState() {
    super.initState();
    _descController = TextEditingController(text: _isEditing ? widget.expense!['description'] : '');
    _amountController = TextEditingController(text: _isEditing ? (widget.expense!['amount']?.toString() ?? '') : '');
    _quantityController = TextEditingController(text: _isEditing ? (widget.expense!['quantity']?.toString() ?? '1') : '1');

    _isRecurring = false;
    if (_isEditing && widget.expense!['isRecurring'] != null) {
      _isRecurring = widget.expense!['isRecurring'] == true ||
          widget.expense!['isRecurring'] == 'true' ||
          widget.expense!['isRecurring'] == 1;
    }

    _category = _isEditing ? (widget.expense!['category'] ?? 'other') : 'other';
    _metric = _isEditing ? (widget.expense!['metric'] ?? 'cac') : 'cac';
  }

  @override
  void dispose() {
    _descController.dispose();
    _amountController.dispose();
    _quantityController.dispose();
    super.dispose();
  }

  Future<void> _saveExpense() async {
    final desc = _descController.text.trim();
    final amountText = _amountController.text.trim().replaceAll(',', '.');
    final amount = double.tryParse(amountText);
    final quantity = int.tryParse(_quantityController.text.trim()) ?? 1;

    if (desc.isEmpty || amount == null || quantity < 1) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Preencha os campos corretamente.'), backgroundColor: Colors.redAccent),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final convex = ref.read(convexClientProvider);

      if (_isEditing) {
        await convex.mutation('gt_expenses:update', {
          'id': widget.expense!['id'],
          'description': desc,
          'amount': amount,
          'quantity': quantity,
          'is_recurring': _isRecurring,
          'category': _category,
          'metric': _metric,
        });
      } else {
        await convex.mutation('gt_expenses:create', {
          'description': desc,
          'amount': amount,
          'quantity': quantity,
          'is_recurring': _isRecurring,
          'category': _category,
          'metric': _metric,
          'date': DateTime.now().toIso8601String(),
          if (widget.productId != null) 'productId': widget.productId,
        });
      }

      if (mounted) {
        Navigator.pop(context, true); // Return true to signal success
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao salvar custo: $e'), backgroundColor: Colors.redAccent),
        );
      }
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FlowBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white),
            onPressed: () => Navigator.pop(context),
          ),
          title: FlowAppBarTitle(
            title: _isEditing ? 'Editar Custo' : 'Novo Custo / Despesa',
            icon: Icons.account_balance_wallet,
          ),
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: _descController,
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    labelText: 'Descrição (Ex: Módulo GPS)',
                    labelStyle: TextStyle(color: Colors.white.withValues(alpha: 0.5)),
                    filled: true,
                    fillColor: const Color(0xFF1F2833),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    prefixIcon: const Icon(Icons.description, color: Colors.white54),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: TextField(
                        controller: _amountController,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        style: const TextStyle(color: Colors.white),
                        decoration: InputDecoration(
                          labelText: 'Valor (R\$)',
                          labelStyle: TextStyle(color: Colors.white.withValues(alpha: 0.5)),
                          filled: true,
                          fillColor: const Color(0xFF1F2833),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          prefixIcon: const Icon(Icons.attach_money, color: Colors.white54),
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      flex: 1,
                      child: TextField(
                        controller: _quantityController,
                        keyboardType: TextInputType.number,
                        style: const TextStyle(color: Colors.white),
                        decoration: InputDecoration(
                          labelText: 'Qtd.',
                          labelStyle: TextStyle(color: Colors.white.withValues(alpha: 0.5)),
                          filled: true,
                          fillColor: const Color(0xFF1F2833),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          prefixIcon: const Icon(Icons.numbers, color: Colors.white54),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1F2833),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: _category,
                      dropdownColor: const Color(0xFF1F2833),
                      style: const TextStyle(color: Colors.white, fontSize: 16),
                      icon: const Icon(Icons.arrow_drop_down, color: Colors.white54),
                      isExpanded: true,
                      items: const [
                        DropdownMenuItem(value: 'equipment', child: Text('Equipamentos')),
                        DropdownMenuItem(value: 'sim_card', child: Text('Chip (M2M)')),
                        DropdownMenuItem(value: 'marketing', child: Text('Marketing')),
                        DropdownMenuItem(value: 'other', child: Text('Outros')),
                      ],
                      onChanged: (val) {
                        if (val != null) setState(() => _category = val);
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                const Text('Métrica de Destino', style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1F2833),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: _metric,
                      dropdownColor: const Color(0xFF1F2833),
                      style: const TextStyle(color: Colors.white, fontSize: 16),
                      icon: const Icon(Icons.arrow_drop_down, color: Colors.white54),
                      isExpanded: true,
                      items: const [
                        DropdownMenuItem(value: 'cac', child: Text('CAC (Custo de Aquisição de Clientes)')),
                        DropdownMenuItem(value: 'opex', child: Text('OpEx / Outros (Gasto Geral)')),
                      ],
                      onChanged: (val) {
                        if (val != null) setState(() => _metric = val);
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFF1F2833),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: SwitchListTile(
                    title: const Text('Custo Fixo Mensal (Recorrente)?', style: TextStyle(color: Colors.white, fontSize: 16)),
                    value: _isRecurring,
                    activeThumbColor: const Color(0xFF45F245),
                    activeTrackColor: const Color(0xFF45F245).withValues(alpha: 0.3),
                    onChanged: (val) => setState(() => _isRecurring = val),
                  ),
                ),
                const SizedBox(height: 48),
                SizedBox(
                  height: 56,
                  child: ElevatedButton.icon(
                    onPressed: _isLoading ? null : _saveExpense,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF45F245),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                    icon: _isLoading
                        ? const SizedBox(
                            width: 20, height: 20, child: CircularProgressIndicator(color: Colors.black, strokeWidth: 2))
                        : const Icon(Icons.save, color: Colors.black),
                    label: Text(
                      _isLoading ? 'SALVANDO...' : 'SALVAR CUSTO',
                      style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize: 16),
                    ),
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
