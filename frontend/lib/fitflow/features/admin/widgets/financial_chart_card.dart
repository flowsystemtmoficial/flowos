import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/providers/visibility_provider.dart';

class FinancialChartCard extends ConsumerWidget {
  final Map<String, dynamic>? stats;

  const FinancialChartCard({super.key, required this.stats});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currencyFormat = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');
    final hideValues = ref.watch(hideValuesProvider);
    
    final received = double.tryParse(stats?['receivedRevenue']?.toString() ?? '0') ?? 0.0;
    final pending = double.tryParse(stats?['pendingRevenue']?.toString() ?? '0') ?? 0.0;
    final lateRevenue = double.tryParse(stats?['lateRevenue']?.toString() ?? '0') ?? 0.0;
    final cancelledRevenue = double.tryParse(stats?['cancelledRevenue']?.toString() ?? '0') ?? 0.0;
    final totalExpected = received + pending + lateRevenue;
    final totalPie = totalExpected + cancelledRevenue;

    final hasData = totalPie > 0;

    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16.0, sigmaY: 16.0),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: const Color(0xFF09090B),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: const Color(0xFF1F2937)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.15),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.pie_chart_outline_rounded, color: Color(0xFF00F0FF), size: 24),
                  SizedBox(width: 12),
                  Text(
                    'Distribuição Financeira',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      letterSpacing: 0.2,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  // Pie Chart
                  SizedBox(
                    width: 120,
                    height: 120,
                    child: PieChart(
                      PieChartData(
                        sectionsSpace: 4,
                        centerSpaceRadius: 35,
                        startDegreeOffset: -90,
                        sections: hasData
                            ? [
                                PieChartSectionData(
                                  color: Colors.greenAccent,
                                  value: received,
                                  title: '',
                                  radius: 18,
                                ),
                                PieChartSectionData(
                                  color: const Color(0xFFFF6D00),
                                  value: pending,
                                  title: '',
                                  radius: 18,
                                ),
                                PieChartSectionData(
                                  color: Colors.redAccent,
                                  value: lateRevenue,
                                  title: '',
                                  radius: 18,
                                ),
                                PieChartSectionData(
                                  color: Colors.grey,
                                  value: cancelledRevenue,
                                  title: '',
                                  radius: 18,
                                ),
                              ]
                            : [
                                PieChartSectionData(
                                  color: Colors.white24,
                                  value: 1,
                                  title: '',
                                  radius: 18,
                                ),
                              ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 24),
                  // Legend
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildLegendItem(
                          'Recebido',
                          hideValues ? 'R\$ ••••' : currencyFormat.format(received),
                          Colors.greenAccent,
                          totalPie > 0 ? (received / totalPie * 100) : 0,
                          hideValues,
                        ),
                        const SizedBox(height: 12),
                        _buildLegendItem(
                          'Pendente',
                          hideValues ? 'R\$ ••••' : currencyFormat.format(pending),
                          const Color(0xFFFF6D00),
                          totalPie > 0 ? (pending / totalPie * 100) : 0,
                          hideValues,
                        ),
                        const SizedBox(height: 12),
                        _buildLegendItem(
                          'Atrasado',
                          hideValues ? 'R\$ ••••' : currencyFormat.format(lateRevenue),
                          Colors.redAccent,
                          totalPie > 0 ? (lateRevenue / totalPie * 100) : 0,
                          hideValues,
                        ),
                        const SizedBox(height: 12),
                        _buildLegendItem(
                          'Cancelou/Mês',
                          hideValues ? 'R\$ ••••' : currencyFormat.format(cancelledRevenue),
                          Colors.grey,
                          totalPie > 0 ? (cancelledRevenue / totalPie * 100) : 0,
                          hideValues,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (hasData) ...[
                const SizedBox(height: 20),
                const Divider(color: Colors.white10, height: 1),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Faturamento Total Esperado',
                      style: TextStyle(color: Colors.white54, fontSize: 13),
                    ),
                    Text(
                      hideValues ? 'R\$ ••••' : currencyFormat.format(totalExpected),
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLegendItem(String label, String value, Color color, double? percentage, bool hideValues) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 8),
            Text(
              label,
              style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w500),
            ),
            const Spacer(),
            if (percentage != null)
              Text(
                hideValues ? '••%' : '${percentage.toStringAsFixed(1)}%',
                style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.bold),
              ),
          ],
        ),
        const SizedBox(height: 2),
        Padding(
          padding: const EdgeInsets.only(left: 16),
          child: Text(
            value,
            style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold),
          ),
        ),
      ],
    );
  }
}
