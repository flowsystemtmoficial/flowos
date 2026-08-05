import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/network/convex_client.dart';
import '../../../core/widgets/flow_header.dart';

class FlowOSCostsScreen extends ConsumerStatefulWidget {
  const FlowOSCostsScreen({Key? key}) : super(key: key);

  @override
  ConsumerState<FlowOSCostsScreen> createState() => _FlowOSCostsScreenState();
}

class _FlowOSCostsScreenState extends ConsumerState<FlowOSCostsScreen> {
  List<dynamic> _expenses = [];
  bool _isLoading = true;
  String? _errorMsg;

  @override
  void initState() {
    super.initState();
    _fetchExpenses();
  }

  Future<void> _fetchExpenses() async {
    try {
      final convex = ref.read(convexClientProvider);
      final result = await convex.query('gt_expenses:list', {});
      if (mounted) {
        setState(() {
          _expenses = List<dynamic>.from(result ?? []);
          _isLoading = false;
          _errorMsg = null;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMsg = e.toString();
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _createExpense(String description, double amount, bool isRecurring, String category) async {
    setState(() => _isLoading = true);
    try {
      final convex = ref.read(convexClientProvider);
      await convex.mutation('gt_expenses:create', {
        'description': description,
        'amount': amount,
        'is_recurring': isRecurring,
        'category': category,
        'date': DateTime.now().toIso8601String(),
      });
      _fetchExpenses();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao criar custo: $e'), backgroundColor: Colors.redAccent),
        );
      }
      setState(() => _isLoading = false);
    }
  }

  Future<void> _deleteExpense(String id) async {
    setState(() => _isLoading = true);
    try {
      final convex = ref.read(convexClientProvider);
      await convex.mutation('gt_expenses:remove', {'id': id});
      _fetchExpenses();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao excluir custo: $e'), backgroundColor: Colors.redAccent),
        );
      }
      setState(() => _isLoading = false);
    }
  }

  Future<void> _updateExpense(String id, String description, double amount, bool isRecurring, String category) async {
    setState(() => _isLoading = true);
    try {
      final convex = ref.read(convexClientProvider);
      await convex.mutation('gt_expenses:update', {
        'id': id,
        'description': description,
        'amount': amount,
        'is_recurring': isRecurring,
        'category': category,
      });
      _fetchExpenses();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao atualizar custo: $e'), backgroundColor: Colors.redAccent),
        );
      }
      setState(() => _isLoading = false);
    }
  }

  void _showExpenseDialog({Map<String, dynamic>? expense}) {
    final isEditing = expense != null;
    final descController = TextEditingController(text: isEditing ? expense['description'] : '');
    final amountController = TextEditingController(text: isEditing ? (expense['amount']?.toString() ?? '') : '');
    
    // Postgres bool parsing robusto
    bool isRecurring = false;
    if (isEditing && expense['isRecurring'] != null) {
      isRecurring = expense['isRecurring'] == true || expense['isRecurring'] == 'true' || expense['isRecurring'] == 1;
    }
    
    String category = isEditing ? (expense['category'] ?? 'other') : 'other';

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: const Color(0xFF1F2833),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(isEditing ? 'EDITAR CUSTO' : 'NOVO CUSTO / DESPESA', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: descController,
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    labelText: 'Descrição (Ex: Módulo GPS)',
                    labelStyle: TextStyle(color: Colors.white.withOpacity(0.5)),
                    filled: true,
                    fillColor: const Color(0xFF0B0C10),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: amountController,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    labelText: 'Valor (R\$)',
                    labelStyle: TextStyle(color: Colors.white.withOpacity(0.5)),
                    filled: true,
                    fillColor: const Color(0xFF0B0C10),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Categoria:', style: TextStyle(color: Colors.white70)),
                    DropdownButton<String>(
                      value: category,
                      dropdownColor: const Color(0xFF1F2833),
                      style: const TextStyle(color: Colors.white),
                      items: const [
                        DropdownMenuItem(value: 'equipment', child: Text('Equipamentos')),
                        DropdownMenuItem(value: 'sim_card', child: Text('Chip (M2M)')),
                        DropdownMenuItem(value: 'marketing', child: Text('Marketing')),
                        DropdownMenuItem(value: 'other', child: Text('Outros')),
                      ],
                      onChanged: (val) {
                        if (val != null) setDialogState(() => category = val);
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SwitchListTile(
                  title: const Text('Custo Fixo Mensal (Recorrente)?', style: TextStyle(color: Colors.white70, fontSize: 14)),
                  value: isRecurring,
                  activeColor: const Color(0xFF45F245),
                  onChanged: (val) => setDialogState(() => isRecurring = val),
                  contentPadding: EdgeInsets.zero,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('CANCELAR', style: TextStyle(color: Colors.white54)),
            ),
            ElevatedButton(
              onPressed: () {
                final desc = descController.text.trim();
                final amountStr = amountController.text.trim().replaceAll(',', '.');
                final amount = double.tryParse(amountStr) ?? 0.0;
                
                if (desc.isNotEmpty && amount > 0) {
                  Navigator.pop(context);
                  if (isEditing) {
                    _updateExpense(expense['_id'], desc, amount, isRecurring, category);
                  } else {
                    _createExpense(desc, amount, isRecurring, category);
                  }
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF45F245),
                foregroundColor: Colors.black,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              child: Text(isEditing ? 'SALVAR' : 'ADICIONAR CUSTO', style: const TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryCard(String title, double value, IconData icon, Color color) {
    final currencyFormat = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: const Color(0xFF1F2833),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withOpacity(0.3), width: 1.5),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: color, size: 28),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title.toUpperCase(),
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.6),
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.2,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    currencyFormat.format(value),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    double totalRecurring = 0.0;
    double totalOneOff = 0.0;

    for (var exp in _expenses) {
      final amount = (exp['amount'] as num?)?.toDouble() ?? 0.0;
      final isRecurring = exp['isRecurring'] == true || exp['isRecurring'] == 'true' || exp['isRecurring'] == 1;
      if (isRecurring) {
        totalRecurring += amount;
      } else {
        totalOneOff += amount;
      }
    }

    return Scaffold(
      backgroundColor: const Color(0xFF0B0C10),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showExpenseDialog(),
        backgroundColor: const Color(0xFF45F245),
        icon: const Icon(Icons.add, color: Colors.black),
        label: const Text('NOVO CUSTO', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
      ),
      body: SafeArea(
        child: Column(
          children: [
            const FlowHeader(title: 'Custos da Empresa', icon: Icons.account_balance_wallet),
            if (_isLoading)
              const Expanded(child: Center(child: CircularProgressIndicator(color: Color(0xFF45F245))))
            else if (_errorMsg != null)
              Expanded(
                child: Center(
                  child: Text(
                    'Erro: $_errorMsg',
                    style: const TextStyle(color: Colors.redAccent),
                  ),
                ),
              )
            else ...[
              Padding(
                padding: const EdgeInsets.all(24.0),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final isWide = constraints.maxWidth > 600;
                    if (isWide) {
                      return Row(
                        children: [
                          _buildSummaryCard('Custos Fixos Mensais', totalRecurring, Icons.autorenew, Colors.orangeAccent),
                          const SizedBox(width: 24),
                          _buildSummaryCard('Gastos Únicos Acumulados', totalOneOff, Icons.shopping_cart_outlined, Colors.redAccent),
                        ],
                      );
                    } else {
                      return Column(
                        children: [
                          Row(
                            children: [
                              _buildSummaryCard('Custos Fixos', totalRecurring, Icons.autorenew, Colors.orangeAccent),
                            ],
                          ),
                          const SizedBox(height: 16),
                          Row(
                            children: [
                              _buildSummaryCard('Gastos Únicos', totalOneOff, Icons.shopping_cart_outlined, Colors.redAccent),
                            ],
                          ),
                        ],
                      );
                    }
                  },
                ),
              ),
              Expanded(
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 24.0).copyWith(bottom: 24.0),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1F2833),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.white10),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: _expenses.isEmpty
                        ? const Center(
                            child: Text(
                              'Nenhum custo registrado.',
                              style: TextStyle(color: Colors.white54, fontSize: 16),
                            ),
                          )
                        : ListView.separated(
                            itemCount: _expenses.length,
                            separatorBuilder: (context, index) => const Divider(color: Colors.white10, height: 1),
                            itemBuilder: (context, index) {
                              final expense = _expenses[index];
                              final amount = (expense['amount'] as num?)?.toDouble() ?? 0.0;
                              final isRecurring = expense['isRecurring'] == true || expense['isRecurring'] == 'true' || expense['isRecurring'] == 1;

                              final desc = expense['description']?.toString() ?? 'Sem descrição';
                              
                              final dateStr = (expense['date'] ?? expense['created_at'])?.toString();
                              String formattedDate = '';
                              if (dateStr != null) {
                                try {
                                  formattedDate = DateFormat('dd/MM/yyyy HH:mm').format(DateTime.parse(dateStr).toLocal());
                                } catch (_) {}
                              }

                              IconData catIcon;
                              switch (expense['category']) {
                                case 'equipment': catIcon = Icons.router; break;
                                case 'sim_card': catIcon = Icons.sim_card; break;
                                case 'marketing': catIcon = Icons.campaign; break;
                                default: catIcon = Icons.label_outline; break;
                              }

                              final currencyFormat = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');

                              return ListTile(
                                contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                                leading: CircleAvatar(
                                  backgroundColor: const Color(0xFF0B0C10),
                                  child: Icon(catIcon, color: isRecurring ? Colors.orangeAccent : Colors.redAccent, size: 20),
                                ),
                                title: Text(
                                  desc,
                                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                                ),
                                subtitle: Text(
                                  formattedDate,
                                  style: TextStyle(color: Colors.white.withOpacity(0.5), fontSize: 12),
                                ),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      crossAxisAlignment: CrossAxisAlignment.end,
                                      children: [
                                        Text(
                                          currencyFormat.format(amount),
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontWeight: FontWeight.bold,
                                            fontSize: 16,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: isRecurring ? Colors.orangeAccent.withOpacity(0.2) : Colors.redAccent.withOpacity(0.2),
                                            borderRadius: BorderRadius.circular(4),
                                          ),
                                          child: Text(
                                            isRecurring ? 'FIXO / MENSAL' : 'ÚNICO',
                                            style: TextStyle(
                                              color: isRecurring ? Colors.orangeAccent : Colors.redAccent,
                                              fontSize: 10,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(width: 8),
                                    IconButton(
                                      icon: const Icon(Icons.edit_outlined, color: Colors.white70),
                                      hoverColor: Colors.white12,
                                      onPressed: () => _showExpenseDialog(expense: expense),
                                    ),
                                    IconButton(
                                      icon: const Icon(Icons.delete_outline, color: Colors.white38),
                                      hoverColor: Colors.redAccent.withOpacity(0.2),
                                      onPressed: () {
                                        showDialog(
                                          context: context,
                                          builder: (context) => AlertDialog(
                                            backgroundColor: const Color(0xFF1F2833),
                                            title: const Text('Excluir custo?', style: TextStyle(color: Colors.white)),
                                            content: const Text('Tem certeza que deseja remover este registro de custo?', style: TextStyle(color: Colors.white70)),
                                            actions: [
                                              TextButton(
                                                onPressed: () => Navigator.pop(context),
                                                child: const Text('CANCELAR', style: TextStyle(color: Colors.white54)),
                                              ),
                                              TextButton(
                                                onPressed: () {
                                                  Navigator.pop(context);
                                                  _deleteExpense(expense['_id']);
                                                },
                                                child: const Text('EXCLUIR', style: TextStyle(color: Colors.redAccent)),
                                              ),
                                            ],
                                          ),
                                        );
                                      },
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
