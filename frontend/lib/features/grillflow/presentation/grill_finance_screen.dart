import 'dart:ui' as dart_ui;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';

import '../../../../core/config/app_config.dart';

import '../../../../core/widgets/flow_header.dart';
import 'providers/grill_finance_provider.dart';

const _kBackground = Color(0xFF0B0C10);
const _kSurface = Color(0xFF1F2833);
const _kBrasa = Color(0xFFFF4500);
const _kAmbar = Color(0xFFFFB300);
const _kGreen = Color(0xFF00E676);

class GrillFinanceScreen extends ConsumerStatefulWidget {
  const GrillFinanceScreen({super.key});

  @override
  ConsumerState<GrillFinanceScreen> createState() => _GrillFinanceScreenState();
}

class _GrillFinanceScreenState extends ConsumerState<GrillFinanceScreen> {
  final NumberFormat _currencyFormat = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');

  @override
  Widget build(BuildContext context) {
    final financeState = ref.watch(grillFinanceProvider);

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: const FlowHeader(
        title: 'Saúde Financeira',
        icon: Icons.account_balance_wallet_rounded,
        automaticallyImplyLeading: false,
      ),
      body: financeState.when(
        data: (financeData) => RefreshIndicator(
          onRefresh: () => ref.read(grillFinanceProvider.notifier).reload(),
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildHeroCard(financeData),
                const SizedBox(height: 24),
                _buildQuickActions(),
                const SizedBox(height: 32),
                _buildBarChart(financeData),
                const SizedBox(height: 32),
                _buildRecentTransactions(financeData),
                const SizedBox(height: 32),
                _buildReportsSection(context, ref),
                const SizedBox(height: 120),
              ],
            ),
          ),
        ),
        loading: () => const Center(child: CircularProgressIndicator(color: _kGreen)),
        error: (err, stack) => Center(child: Text('Erro ao carregar finanças: $err', style: const TextStyle(color: Colors.white))),
      ),
    );
  }

  Widget _buildReportsSection(BuildContext context, WidgetRef ref) {
    final appConfig = ref.watch(appConfigProvider);
    final primaryColor = appConfig.primaryColor;

    final reports = [
      {'title': 'Relatório de Vendas', 'icon': Icons.point_of_sale},
      {'title': 'Relatório de Vendas por Produto', 'icon': Icons.fastfood},
      {'title': 'Relatório de Cancelamento de Vendas', 'icon': Icons.cancel_presentation},
      {'title': 'Curva ABC das Vendas', 'icon': Icons.sort},
      {'title': 'Mapa de Vendas', 'icon': Icons.map},
      {'title': 'Relatório de Taxas por Funcionário', 'icon': Icons.people},
      {'title': 'Relatório de Caixa', 'icon': Icons.account_balance_wallet},
      {'title': 'Relatório de Pagamentos', 'icon': Icons.payment},
      {'title': 'Relatório de Produtos', 'icon': Icons.inventory_2},
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Relatórios',
          style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, constraints) {
            int crossAxisCount = 2;
            if (constraints.maxWidth > 800) {
              crossAxisCount = 4;
            } else if (constraints.maxWidth > 500) {
              crossAxisCount = 3;
            }

            return GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: crossAxisCount,
                crossAxisSpacing: 16,
                mainAxisSpacing: 16,
                childAspectRatio: 1.1,
              ),
              itemCount: reports.length,
              itemBuilder: (context, index) {
                final report = reports[index];
                return _ReportCard(
                  title: report['title'] as String,
                  icon: report['icon'] as IconData,
                  primaryColor: primaryColor,
                  onTap: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Em breve: ${report['title']}')),
                    );
                  },
                );
              },
            );
          },
        ),
      ],
    );
  }

  Widget _buildHeroCard(FinanceData data) {
    final double margemLiquida = data.totalRevenue > 0
        ? ((data.totalRevenue - data.totalExpenses) / data.totalRevenue) * 100
        : 0;

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          colors: [Color(0xFF0A3D2F), Color(0xFF075E4D), Color(0xFF1A8C6F)],
          begin: Alignment.bottomLeft,
          end: Alignment.topRight,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF075E4D).withOpacity(0.4),
            blurRadius: 15,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Saldo em Caixa',
                style: TextStyle(color: Colors.white70, fontSize: 16, fontWeight: FontWeight.w500),
              ),
              IconButton(
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                icon: const Icon(Icons.refresh, color: Colors.white70, size: 20),
                onPressed: () => ref.read(grillFinanceProvider.notifier).reload(),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            _currencyFormat.format(data.balance),
            style: const TextStyle(color: Colors.white, fontSize: 36, fontWeight: FontWeight.bold, letterSpacing: -1),
          ),
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _buildMiniKpi('Receitas (Mês)', _currencyFormat.format(data.totalRevenue), true),
              Container(width: 1, height: 40, color: Colors.white24),
              _buildMiniKpi('Despesas (Mês)', _currencyFormat.format(data.totalExpenses), false),
              Container(width: 1, height: 40, color: Colors.white24),
              _buildMiniKpi('Margem Líquida', '${margemLiquida.toStringAsFixed(1)}%', margemLiquida >= 0),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMiniKpi(String label, String value, bool isPositive) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(color: Colors.white60, fontSize: 12),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            color: isPositive ? Colors.white : const Color(0xFFFF8A80),
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _buildQuickActions() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceAround,
      children: [
        _buildActionBtn(Icons.add_circle_outline, 'Nova Receita', _kGreen, () => _showAddTransactionModal(true)),
        _buildActionBtn(Icons.remove_circle_outline, 'Nova Despesa', Colors.redAccent, () => _showAddTransactionModal(false)),
        _buildActionBtn(Icons.description_outlined, 'Extrato', Colors.blueAccent, () {}),
      ],
    );
  }

  void _showAddTransactionModal(bool isIncome) {
    final amountController = TextEditingController();
    final descriptionController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: _kSurface,
          title: Text(isIncome ? 'Nova Receita' : 'Nova Despesa', style: const TextStyle(color: Colors.white)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: amountController,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(
                  labelText: 'Valor (R\$)',
                  labelStyle: TextStyle(color: Colors.white70),
                  enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: Colors.white24)),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: descriptionController,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(
                  labelText: 'Descrição',
                  labelStyle: TextStyle(color: Colors.white70),
                  enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: Colors.white24)),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancelar', style: TextStyle(color: Colors.white70)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: isIncome ? _kGreen : Colors.redAccent),
              onPressed: () async {
                final amount = double.tryParse(amountController.text.replaceAll(',', '.')) ?? 0;
                final desc = descriptionController.text;
                if (amount > 0 && desc.isNotEmpty) {
                  Navigator.pop(context);
                  await ref.read(grillFinanceProvider.notifier).addTransaction(
                    type: isIncome ? 'income' : 'expense',
                    amount: amount,
                    description: desc,
                  );
                }
              },
              child: const Text('Salvar', style: TextStyle(color: Colors.white)),
            ),
          ],
        );
      },
    );
  }

  Widget _buildActionBtn(IconData icon, String label, Color color, VoidCallback onTap) {
    return Column(
      children: [
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: const Color(0xFF161B22).withOpacity(0.8),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: color.withOpacity(0.3)),
            ),
            child: Icon(icon, color: color, size: 28),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          label,
          style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w500),
        ),
      ],
    );
  }

  Widget _buildBarChart(FinanceData data) {
    double maxY = 100;
    for (var i = 0; i < 7; i++) {
      if (data.incomeChart[i] > maxY) maxY = data.incomeChart[i];
      if (data.expenseChart[i] > maxY) maxY = data.expenseChart[i];
    }
    // Add 20% padding
    maxY = maxY * 1.2;

    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: Container(
        height: 320,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: const Color(0xFF161B22).withOpacity(0.6),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.white.withOpacity(0.05)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Receitas vs Despesas (Semana)',
                  style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                ),
                Icon(Icons.more_horiz, color: Colors.white54),
              ],
            ),
            const SizedBox(height: 24),
            Expanded(
              child: BarChart(
                BarChartData(
                  alignment: BarChartAlignment.spaceAround,
                  maxY: maxY,
                  barTouchData: BarTouchData(enabled: false),
                  titlesData: FlTitlesData(
                    show: true,
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        getTitlesWidget: (double value, TitleMeta meta) {
                          const style = TextStyle(color: Colors.white54, fontWeight: FontWeight.bold, fontSize: 12);
                          String text = switch (value.toInt()) {
                            0 => 'Seg',
                            1 => 'Ter',
                            2 => 'Qua',
                            3 => 'Qui',
                            4 => 'Sex',
                            5 => 'Sáb',
                            6 => 'Dom',
                            _ => '',
                          };
                          return SideTitleWidget(axisSide: meta.axisSide, child: Text(text, style: style));
                        },
                      ),
                    ),
                    leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  ),
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    horizontalInterval: (maxY / 4) == 0 ? 1 : maxY / 4,
                    getDrawingHorizontalLine: (value) {
                      return FlLine(color: Colors.white10, strokeWidth: 1);
                    },
                  ),
                  borderData: FlBorderData(show: false),
                  barGroups: List.generate(7, (i) => _makeGroupData(i, data.incomeChart[i], data.expenseChart[i])),
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _Indicator(color: _kGreen, text: 'Receitas'),
                SizedBox(width: 16),
                _Indicator(color: Colors.redAccent, text: 'Despesas'),
              ],
            ),
          ],
        ),
      ),
    );
  }

  BarChartGroupData _makeGroupData(int x, double income, double expense) {
    return BarChartGroupData(
      x: x,
      barRods: [
        BarChartRodData(
          toY: income,
          color: _kGreen,
          width: 8,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
        ),
        BarChartRodData(
          toY: expense,
          color: Colors.redAccent,
          width: 8,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
        ),
      ],
    );
  }

  Widget _buildRecentTransactions(FinanceData data) {
    if (data.recentTransactions.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 32),
        child: Center(
          child: Text('Nenhuma transação recente.', style: TextStyle(color: Colors.white54)),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Transações Recentes',
          style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 16),
        ...data.recentTransactions.map((tx) {
          final isIncome = tx.type == 'income';
          return _buildTransactionTile(
            icon: isIncome ? Icons.add_circle_outline : Icons.remove_circle_outline,
            title: tx.description.isNotEmpty ? tx.description : 'Transação',
            date: DateFormat('dd/MM HH:mm').format(tx.date),
            amount: _currencyFormat.format(tx.amount),
            isIncome: isIncome,
          );
        }),
      ],
    );
  }

  Widget _buildTransactionTile({
    required IconData icon,
    required String title,
    required String date,
    required String amount,
    required bool isIncome,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF161B22).withOpacity(0.5),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withOpacity(0.05)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: (isIncome ? _kGreen : Colors.redAccent).withOpacity(0.15),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: isIncome ? _kGreen : Colors.redAccent, size: 20),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 4),
                Text(
                  date,
                  style: const TextStyle(color: Colors.white54, fontSize: 13),
                ),
              ],
            ),
          ),
          Text(
            '${isIncome ? '+' : '-'} $amount',
            style: TextStyle(
              color: isIncome ? _kGreen : Colors.redAccent,
              fontSize: 15,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}

class _Indicator extends StatelessWidget {
  final Color color;
  final String text;

  const _Indicator({required this.color, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(width: 12, height: 12, decoration: BoxDecoration(shape: BoxShape.circle, color: color)),
        const SizedBox(width: 8),
        Text(text, style: const TextStyle(color: Colors.white70, fontSize: 13)),
      ],
    );
  }
}

class _ReportCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color primaryColor;
  final VoidCallback onTap;

  const _ReportCard({
    required this.title,
    required this.icon,
    required this.primaryColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: BackdropFilter(
        filter: dart_ui.ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            splashColor: primaryColor.withOpacity(0.2),
            highlightColor: primaryColor.withOpacity(0.1),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF161B22).withOpacity(0.6),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.white.withOpacity(0.05)),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: primaryColor.withOpacity(0.1),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      icon,
                      color: primaryColor,
                      size: 32,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
