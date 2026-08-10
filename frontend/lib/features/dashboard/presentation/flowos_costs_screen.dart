import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/network/convex_client.dart';
import '../../../core/widgets/flow_header.dart';
import '../../../core/theme/flow_background.dart';
import 'flowos_expense_form_screen.dart';
import 'widgets/flowos_cash_flow_chart.dart';
import 'widgets/flowos_cumulative_cash_flow_chart.dart';
import 'widgets/flowos_growth_impact_chart.dart';
import 'widgets/flowos_success_impact_chart.dart';

class FlowOSCostsScreen extends ConsumerStatefulWidget {
  final String? productId;
  final String? productName;
  final Map<String, dynamic>? productData;

  const FlowOSCostsScreen({
    super.key,
    this.productId,
    this.productName,
    this.productData,
  });

  @override
  ConsumerState<FlowOSCostsScreen> createState() => _FlowOSCostsScreenState();
}

class _FlowOSCostsScreenState extends ConsumerState<FlowOSCostsScreen> {
  List<dynamic> _expenses = [];
  Map<String, dynamic>? _dbProductConfig;
  bool _isLoading = true;
  String? _errorMsg;

  @override
  void initState() {
    super.initState();
    _fetchExpenses();
  }

  String _getEcosystemName(String productId) {
    switch (productId) {
      case 'guardian':
        return 'guardian_tracker';
      case 'barberflow':
        return 'barber_flow';
      case 'grillflow':
        return 'grill_flow';
      default:
        return productId;
    }
  }

  Future<void> _fetchExpenses() async {
    try {
      final convex = ref.read(convexClientProvider);
      final expensesResult = await convex.query('gt_expenses:list', {
        if (widget.productId != null) 'productId': widget.productId,
      });

      if (widget.productId != null) {
        final ecosystem = _getEcosystemName(widget.productId!);
        final configResult = await convex.query('system:getConfigByEcosystem', {
          'ecosystem': ecosystem,
        });
        if (mounted) {
          setState(() {
            _dbProductConfig = configResult != null ? Map<String, dynamic>.from(configResult) : null;
          });
        }
      }

      if (mounted) {
        setState(() {
          _expenses = List<dynamic>.from(expensesResult ?? []);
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
        if (widget.productId != null) 'productId': widget.productId,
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

  Future<void> _openExpenseForm({Map<String, dynamic>? expense}) async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => FlowOSExpenseFormScreen(
          expense: expense,
          productId: widget.productId,
        ),
      ),
    );

    if (result == true) {
      _fetchExpenses();
    }
  }

  Widget _buildSummaryCard(String title, double value, IconData icon, Color color) {
    final currencyFormat = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: const Color(0xFF1F2833),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withValues(alpha: 0.3), width: 1.5),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.1),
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
                      color: Colors.white.withValues(alpha: 0.6),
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
    double totalCacPerClient = 0.0;
    double totalRecurringPerClient = 0.0;

    for (var exp in _expenses) {
      final amount = (exp['amount'] as num?)?.toDouble() ?? 0.0;
      final quantity = (exp['quantity'] as num?)?.toInt() ?? 1;
      final isRecurring = exp['isRecurring'] == true || exp['isRecurring'] == 'true' || exp['isRecurring'] == 1;
      final metric = exp['metric'] as String? ?? 'cac';
      
      final safeQuantity = quantity > 0 ? quantity : 1;
      final unitAmount = amount / safeQuantity;

      if (isRecurring) {
        totalRecurring += amount;
        totalRecurringPerClient += unitAmount;
      } else {
        totalOneOff += amount;
      }
      
      if (metric == 'cac') {
        totalCacPerClient += unitAmount;
      }
    }

    final double totalCac = totalCacPerClient;
    double mrr = 0.0;
    double setupFee = 0.0;

    double monthlyPrice = 0.0;

    if (widget.productData != null) {
      monthlyPrice = (widget.productData!['monthly_price'] as num?)?.toDouble() ?? 0.0;
      setupFee = (widget.productData!['setup_fee'] as num?)?.toDouble() ?? 0.0;
    }

    if (_dbProductConfig != null) {
      final dbPrice = (_dbProductConfig!['monthlyPrice'] as num?)?.toDouble();
      if (dbPrice != null && dbPrice > 0) {
        monthlyPrice = dbPrice;
      }
      final dbSetup = (_dbProductConfig!['setupFee'] as num?)?.toDouble();
      if (dbSetup != null && dbSetup > 0) {
        setupFee = dbSetup;
      }
    }

    double marginPercent = 1.0;
    if (monthlyPrice > 0) {
      marginPercent = (monthlyPrice - totalRecurringPerClient) / monthlyPrice;
      if (marginPercent < 0) marginPercent = 0.0;
    }

mrr = monthlyPrice * marginPercent;

    return FlowBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => _openExpenseForm(),
          backgroundColor: const Color(0xFF45F245),
          icon: const Icon(Icons.add, color: Colors.black),
          label: const Text('NOVO CUSTO', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
        ),
        body: SafeArea(
          child: Column(
            children: [
              FlowHeader(
                title: widget.productName != null ? 'Custos - ${widget.productName}' : 'Custos da Empresa',
                icon: Icons.account_balance_wallet,
              ),
              Expanded(
                child: _isLoading
                    ? const Center(child: CircularProgressIndicator(color: Color(0xFF45F245)))
                    : _errorMsg != null
                        ? Center(
                            child: Text(
                              'Erro: $_errorMsg',
                              style: const TextStyle(color: Colors.redAccent),
                            ),
                          )
                        : SingleChildScrollView(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (widget.productData != null)
                                  Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 8.0),
                                    child: LayoutBuilder(
                                      builder: (context, constraints) {
                                        final isWide = constraints.maxWidth > 900;
                                        if (isWide) {
                                          return Row(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Expanded(
                                                child: FlowOSCashFlowChart(
                                                  cac: totalCac,
                                                  mrr: mrr,
                                                  setupFee: setupFee,
                                                  marginPercent: marginPercent,
                                                ),
                                              ),
                                              const SizedBox(width: 24),
                                              Expanded(
                                                child: FlowOSCumulativeCashFlowChart(
                                                  cac: totalCac,
                                                  mrr: mrr,
                                                  setupFee: setupFee,
                                                ),
                                              ),
                                            ],
                                          );
                                        } else {
                                          return Column(
                                            crossAxisAlignment: CrossAxisAlignment.stretch,
                                            children: [
                                              FlowOSCashFlowChart(
                                                cac: totalCac,
                                                mrr: mrr,
                                                setupFee: setupFee,
                                                marginPercent: marginPercent,
                                              ),
                                              const SizedBox(height: 24),
                                              FlowOSCumulativeCashFlowChart(
                                                cac: totalCac,
                                                mrr: mrr,
                                                setupFee: setupFee,
                                              ),
                                            ],
                                          );
                                        }
                                      },
                                    ),
                                  ),
                                if (widget.productData != null)
                                  Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 8.0),
                                    child: LayoutBuilder(
                                      builder: (context, constraints) {
                                        final isWide = constraints.maxWidth > 900;
                                        if (isWide) {
                                          return Row(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Expanded(
                                                child: FlowOSGrowthImpactChart(
                                                  cac: totalCac,
                                                  mrr: mrr,
                                                  setupFee: setupFee,
                                                ),
                                              ),
                                              const SizedBox(width: 24),
                                              Expanded(
                                                child: FlowOSSuccessImpactChart(
                                                  cac: totalCac,
                                                  mrr: mrr,
                                                  setupFee: setupFee,
                                                ),
                                              ),
                                            ],
                                          );
                                        } else {
                                          return Column(
                                            crossAxisAlignment: CrossAxisAlignment.stretch,
                                            children: [
                                              FlowOSGrowthImpactChart(
                                                cac: totalCac,
                                                mrr: mrr,
                                                setupFee: setupFee,
                                              ),
                                              const SizedBox(height: 24),
                                              FlowOSSuccessImpactChart(
                                                cac: totalCac,
                                                mrr: mrr,
                                                setupFee: setupFee,
                                              ),
                                            ],
                                          );
                                        }
                                      },
                                    ),
                                  ),
                                Padding(
                                  padding: const EdgeInsets.all(24.0),
                                  child: LayoutBuilder(
                                    builder: (context, constraints) {
                                      final isWide = constraints.maxWidth > 600;
                                      if (isWide) {
                                        return Row(
                                          crossAxisAlignment: CrossAxisAlignment.start,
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
                                Container(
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
                                            child: Padding(
                                              padding: EdgeInsets.symmetric(vertical: 48.0),
                                              child: Text(
                                                'Nenhum custo registrado.',
                                                style: TextStyle(color: Colors.white54, fontSize: 16),
                                              ),
                                            ),
                                          )
                                        : ListView.separated(
                                            shrinkWrap: true,
                                            physics: const NeverScrollableScrollPhysics(),
                                            itemCount: _expenses.length,
                                            separatorBuilder: (context, index) => const Divider(color: Colors.white10, height: 1),
                                            itemBuilder: (context, index) {
                                              final expense = _expenses[index];
                                              final amount = (expense['amount'] as num?)?.toDouble() ?? 0.0;
                                              final isRecurring = expense['isRecurring'] == true || expense['isRecurring'] == 'true' || expense['isRecurring'] == 1;
                                              final metric = expense['metric'] as String? ?? 'cac';
                                               
                                               final int quantity = (expense['quantity'] as num?)?.toInt() ?? 1;
                                               final String qtyText = quantity > 1 ? ' (x$quantity)' : '';
                                               final desc = (expense['description']?.toString() ?? 'Sem descrição') + qtyText;
                                               
                                               final dateStr = (expense['date'] ?? expense['created_at'])?.toString();
                                               String formattedDate = '';
                                               if (dateStr != null && dateStr.isNotEmpty) {
                                                 try {
                                                   final parsed = int.tryParse(dateStr);
                                                   final date = parsed != null 
                                                       ? DateTime.fromMillisecondsSinceEpoch(parsed).toLocal()
                                                       : DateTime.parse(dateStr).toLocal();
                                                   formattedDate = DateFormat('dd/MM/yyyy HH:mm').format(date);
                                                 } catch (_) {
                                                   formattedDate = dateStr;
                                                 }
                                               }

                                               IconData catIcon;
                                               switch (expense['category']?.toString().toLowerCase()) {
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
                                                  style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 12),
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
                                                        Row(
                                                          children: [
                                                            Container(
                                                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                              decoration: BoxDecoration(
                                                                color: isRecurring ? Colors.orangeAccent.withValues(alpha: 0.2) : Colors.redAccent.withValues(alpha: 0.2),
                                                                borderRadius: BorderRadius.circular(4),
                                                              ),
                                                              child: Text(
                                                                isRecurring ? 'FIXO' : 'ÚNICO',
                                                                style: TextStyle(
                                                                  color: isRecurring ? Colors.orangeAccent : Colors.redAccent,
                                                                  fontSize: 10,
                                                                  fontWeight: FontWeight.bold,
                                                                ),
                                                              ),
                                                            ),
                                                            const SizedBox(width: 4),
                                                            Container(
                                                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                              decoration: BoxDecoration(
                                                                color: metric == 'cac' ? Colors.blueAccent.withValues(alpha: 0.2) : Colors.teal.withValues(alpha: 0.2),
                                                                borderRadius: BorderRadius.circular(4),
                                                              ),
                                                              child: Text(
                                                                metric == 'cac' ? 'CAC' : 'OPEX',
                                                                style: TextStyle(
                                                                  color: metric == 'cac' ? Colors.blueAccent : Colors.teal,
                                                                  fontSize: 10,
                                                                  fontWeight: FontWeight.bold,
                                                                ),
                                                              ),
                                                            ),
                                                          ],
                                                        ),
                                                      ],
                                                    ),
                                                    const SizedBox(width: 8),
                                                    IconButton(
                                                      icon: const Icon(Icons.edit_outlined, color: Colors.white70),
                                                      hoverColor: Colors.white12,
                                                      onPressed: () => _openExpenseForm(expense: expense),
                                                    ),
                                                    IconButton(
                                                      icon: const Icon(Icons.delete_outline, color: Colors.white38),
                                                      hoverColor: Colors.redAccent.withValues(alpha: 0.2),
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
                              ],
                            ),
                          ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
