import os

content = """import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/flow_theme.dart';
import '../../../../core/network/convex_client.dart';
import '../data/finance_service.dart';

class NewExpenseScreen extends ConsumerStatefulWidget {
  const NewExpenseScreen({Key? key}) : super(key: key);

  @override
  ConsumerState<NewExpenseScreen> createState() => _NewExpenseScreenState();
}

class _NewExpenseScreenState extends ConsumerState<NewExpenseScreen> {
  final _titleController = TextEditingController();
  final _amountController = TextEditingController();
  final _observationsController = TextEditingController();
  
  String? _selectedCategory;
  final List<String> _categories = [
    'Aluguel', 'Água', 'Luz', 'Internet', 'Produtos', 'Impostos', 'Marketing', 'Manutenção', 'Outros'
  ];

  DateTime _paymentDate = DateTime.now();
  String? _referenceMonth;
  final List<String> _months = [];

  bool _isLoading = false;

  bool get _canConfirm =>
      _titleController.text.trim().isNotEmpty &&
      _amountController.text.trim().isNotEmpty &&
      _selectedCategory != null &&
      _referenceMonth != null &&
      !_isLoading;

  @override
  void initState() {
    super.initState();
    _titleController.addListener(() => setState(() {}));
    _amountController.addListener(() => setState(() {}));
    
    // Generate months for Dropdown (e.g., Julho/2026, Agosto/2026)
    final now = DateTime.now();
    for (int i = -3; i <= 6; i++) {
      final d = DateTime(now.year, now.month + i, 1);
      final monthStr = DateFormat('MMMM/yyyy', 'pt_BR').format(d);
      final capitalized = monthStr[0].toUpperCase() + monthStr.substring(1);
      _months.add(capitalized);
    }
    _referenceMonth = _months[3]; // Default to current month
  }

  @override
  void dispose() {
    _titleController.dispose();
    _amountController.dispose();
    _observationsController.dispose();
    super.dispose();
  }

  int _parseAmountToCents(String text) {
    final cleaned = text.replaceAll(RegExp(r'[^0-9.,]'), '');
    if (cleaned.isEmpty) return 0;
    final normalized = cleaned.replaceAll(',', '.');
    final val = double.tryParse(normalized) ?? 0.0;
    return (val * 100).round();
  }

  Future<void> _selectDate(BuildContext context) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _paymentDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      builder: (context, child) {
        return Theme(
          data: ThemeData.dark().copyWith(
            colorScheme: const ColorScheme.dark(
              primary: FlowTheme.accentCyan,
              onPrimary: Colors.black,
              surface: FlowTheme.surfaceHighlight,
              onSurface: Colors.white,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      setState(() {
        _paymentDate = picked;
      });
    }
  }

  Future<void> _createExpense() async {
    if (!_canConfirm) return;
    
    setState(() => _isLoading = true);

    try {
      final convex = ref.read(convexClientProvider);
      final amountCents = _parseAmountToCents(_amountController.text);

      await convex.mutation('api:createExpense', {
        'title': _titleController.text.trim(),
        'amountCents': amountCents,
        'category': _selectedCategory,
        'referenceMonth': _referenceMonth,
        'paymentDate': _paymentDate.millisecondsSinceEpoch,
        'observations': _observationsController.text.trim().isEmpty ? null : _observationsController.text.trim(),
      });
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Despesa registrada com sucesso!'),
            backgroundColor: Colors.green,
            behavior: SnackBarBehavior.floating,
          ),
        );
        ref.invalidate(transactionsProvider);
        context.pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao salvar despesa: $e'),
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FlowTheme.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: FlowTheme.textPrimary),
          onPressed: () => context.pop(),
        ),
        title: const Text(
          'Nova Despesa',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildSectionTitle('Dados da Despesa'),
                    const SizedBox(height: 12),
                    _buildTextField(
                      controller: _titleController,
                      hint: 'Descrição (Ex: Conta de Luz)',
                      icon: Icons.description_outlined,
                      autofocus: true,
                    ),
                    const SizedBox(height: 16),
                    _buildTextField(
                      controller: _amountController,
                      hint: 'Valor (Ex: 150,00)',
                      icon: Icons.attach_money,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      prefixText: 'R\$ ',
                    ),
                    const SizedBox(height: 16),
                    
                    // Category Dropdown
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                      decoration: BoxDecoration(
                        color: FlowTheme.surface,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.category_outlined, color: FlowTheme.textSecondary),
                          const SizedBox(width: 16),
                          Expanded(
                            child: DropdownButton<String>(
                              isExpanded: true,
                              dropdownColor: FlowTheme.surfaceHighlight,
                              underline: const SizedBox(),
                              icon: const Icon(Icons.keyboard_arrow_down, color: FlowTheme.textSecondary),
                              hint: const Text('Categoria', style: TextStyle(color: FlowTheme.textSecondary)),
                              value: _selectedCategory,
                              items: _categories.map((c) => DropdownMenuItem(value: c, child: Text(c, style: const TextStyle(color: FlowTheme.textPrimary)))).toList(),
                              onChanged: (val) {
                                setState(() => _selectedCategory = val);
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 36),

                    _buildSectionTitle('Datas e Referência'),
                    const SizedBox(height: 12),
                    
                    // Reference Month Dropdown
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                      decoration: BoxDecoration(
                        color: FlowTheme.surface,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.calendar_view_month, color: FlowTheme.textSecondary),
                          const SizedBox(width: 16),
                          Expanded(
                            child: DropdownButton<String>(
                              isExpanded: true,
                              dropdownColor: FlowTheme.surfaceHighlight,
                              underline: const SizedBox(),
                              icon: const Icon(Icons.keyboard_arrow_down, color: FlowTheme.textSecondary),
                              hint: const Text('Mês de Referência', style: TextStyle(color: FlowTheme.textSecondary)),
                              value: _referenceMonth,
                              items: _months.map((m) => DropdownMenuItem(value: m, child: Text(m, style: const TextStyle(color: FlowTheme.textPrimary)))).toList(),
                              onChanged: (val) {
                                setState(() => _referenceMonth = val);
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Payment Date
                    GestureDetector(
                      onTap: () => _selectDate(context),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
                        decoration: BoxDecoration(
                          color: FlowTheme.surface,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.event, color: FlowTheme.textSecondary),
                            const SizedBox(width: 16),
                            Text(
                              'Data do Pagamento: ${DateFormat('dd/MM/yyyy').format(_paymentDate)}',
                              style: const TextStyle(color: FlowTheme.textPrimary, fontSize: 16),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 36),

                    _buildSectionTitle('Observações'),
                    const SizedBox(height: 12),
                    _buildTextField(
                      controller: _observationsController,
                      hint: 'Observações (opcional)',
                      icon: Icons.notes,
                      maxLines: 3,
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
            
            Padding(
              padding: const EdgeInsets.all(24.0),
              child: SizedBox(
                width: double.infinity,
                height: 56,
                child: ElevatedButton(
                  onPressed: _canConfirm ? _createExpense : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.redAccent,
                    disabledBackgroundColor: FlowTheme.surface,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    elevation: _canConfirm ? 4 : 0,
                  ),
                  child: _isLoading
                      ? const SizedBox(
                          height: 24,
                          width: 24,
                          child: CircularProgressIndicator(color: Colors.black, strokeWidth: 2),
                        )
                      : Text(
                          'Salvar Despesa',
                          style: TextStyle(
                            color: _canConfirm ? Colors.black : Colors.white38,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Text(
      title.toUpperCase(),
      style: const TextStyle(
        color: FlowTheme.textSecondary,
        fontSize: 13,
        fontWeight: FontWeight.bold,
        letterSpacing: 1.2,
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String hint,
    required IconData icon,
    bool autofocus = false,
    int maxLines = 1,
    TextInputType keyboardType = TextInputType.text,
    String? prefixText,
  }) {
    return TextField(
      controller: controller,
      autofocus: autofocus,
      maxLines: maxLines,
      keyboardType: keyboardType,
      style: const TextStyle(color: FlowTheme.textPrimary, fontSize: 16),
      cursorColor: FlowTheme.accentCyan,
      textCapitalization: TextCapitalization.sentences,
      decoration: InputDecoration(
        prefixIcon: Icon(icon, color: FlowTheme.textSecondary),
        prefixText: prefixText,
        prefixStyle: const TextStyle(color: FlowTheme.textPrimary, fontSize: 16, fontWeight: FontWeight.bold),
        hintText: hint,
        hintStyle: TextStyle(color: FlowTheme.textSecondary.withOpacity(0.4)),
        filled: true,
        fillColor: FlowTheme.surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: FlowTheme.accentCyan, width: 2),
        ),
      ),
    );
  }
}
"""

with open('/home/dass/Desktop/flowOS/frontend/lib/features/finance/presentation/new_expense_screen.dart', 'w') as f:
    f.write(content)
