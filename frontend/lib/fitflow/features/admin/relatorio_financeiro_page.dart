import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fl_chart/fl_chart.dart';
import '../../core/auth/auth_provider.dart';

class RelatorioFinanceiroPage extends ConsumerStatefulWidget {
  const RelatorioFinanceiroPage({super.key});

  @override
  ConsumerState<RelatorioFinanceiroPage> createState() => _RelatorioFinanceiroPageState();
}

class _RelatorioFinanceiroPageState extends ConsumerState<RelatorioFinanceiroPage> with SingleTickerProviderStateMixin {
  bool _isLoading = true;
  Map<String, dynamic>? _report;
  String? _error;

  late String _selectedMonth;
  late List<Map<String, String>> _monthOptions;

  late AnimationController _listAnimationController;

  @override
  void initState() {
    super.initState();
    _generateMonthOptions();
    _selectedMonth = _monthOptions.first['value']!;

    _listAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );

    _fetchReport();
  }

  @override
  void dispose() {
    _listAnimationController.dispose();
    super.dispose();
  }

  void _generateMonthOptions() {
    final now = DateTime.now();
    _monthOptions = [];
    
    final monthsPtBr = [
      'Janeiro', 'Fevereiro', 'Março', 'Abril', 'Maio', 'Junho',
      'Julho', 'Agosto', 'Setembro', 'Outubro', 'Novembro', 'Dezembro'
    ];

    for (int i = 0; i < 12; i++) {
      final date = DateTime(now.year, now.month - i, 1);
      final value = "${date.year}-${date.month.toString().padLeft(2, '0')}";
      final label = '${monthsPtBr[date.month - 1]} / ${date.year}';
      _monthOptions.add({'value': value, 'label': label});
    }
  }

  Future<void> _fetchReport() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) throw Exception('Token não encontrado.');

      final data = await client.query('payments:getFinancialReport', {
        'token': token,
        'referenceMonth': _selectedMonth,
        'historyMonths': 6,
      });

      if (mounted) {
        setState(() {
          _report = data;
          _isLoading = false;
        });
        _listAnimationController.forward(from: 0.0);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString().replaceAll('Exception: ', '');
          _isLoading = false;
        });
      }
    }
  }

  Widget _buildAnimatedWidget({required int delay, required Widget child}) {
    final animation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _listAnimationController,
        curve: Interval(
          delay / 1000 > 0.9 ? 0.9 : delay / 1000,
          (delay + 350) / 1000 > 1.0 ? 1.0 : (delay + 350) / 1000,
          curve: Curves.easeOutCubic,
        ),
      ),
    );

    return AnimatedBuilder(
      animation: animation,
      builder: (context, widget) {
        return Opacity(
          opacity: animation.value,
          child: Transform.translate(
            offset: Offset(0, 20 * (1 - animation.value)),
            child: widget,
          ),
        );
      },
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
              // Month Selector (Glassmorphic)
              Padding(
                padding: const EdgeInsets.all(16.0),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.04),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              IconButton(
                                icon: const Icon(Icons.refresh, color: Colors.white70, size: 20),
                                onPressed: _fetchReport,
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(),
                              ),
                              const SizedBox(width: 8),
                              const Text(
                                'Mês',
                                style: TextStyle(color: Colors.white70, fontWeight: FontWeight.bold, fontSize: 14),
                              ),
                            ],
                          ),
                          Theme(
                            data: Theme.of(context).copyWith(
                              canvasColor: const Color(0xFF09090B),
                            ),
                            child: DropdownButton<String>(
                              value: _selectedMonth,
                              dropdownColor: const Color(0xFF09090B),
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                              underline: const SizedBox(),
                              icon: const Icon(Icons.keyboard_arrow_down, color: Color(0xFF00F0FF)),
                              items: _monthOptions.map((opt) {
                                return DropdownMenuItem<String>(
                                  value: opt['value'],
                                  child: Text(opt['label']!),
                                );
                              }).toList(),
                              onChanged: (val) {
                                if (val != null) {
                                  setState(() {
                                    _selectedMonth = val;
                                  });
                                  _fetchReport();
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
      
              // Main Content
              Expanded(
                child: _isLoading
                    ? const Center(
                        child: CircularProgressIndicator(
                          valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF00F0FF)),
                        ),
                      )
                    : _error != null
                        ? Center(child: Text(_error!, style: const TextStyle(color: Colors.redAccent)))
                        : _report == null
                            ? const Center(child: Text('Nenhum dado encontrado.', style: TextStyle(color: Colors.white54)))
                            : _buildReportContent(),
              ),
            ],
          );
  }

  Widget _buildReportContent() {
    final summary = _report!['summary'] ?? {};
    final funnel = _report!['funnel'] ?? {};
    final byType = _report!['byType'] as List<dynamic>? ?? [];
    final byMethod = _report!['byMethod'] as List<dynamic>? ?? [];
    final history = _report!['history'] as List<dynamic>? ?? [];
    final insights = _report!['insights'] as List<dynamic>? ?? [];

    final received = summary['receivedRevenue'] ?? 0.0;
    final expected = funnel['expected'] ?? 0.0;
    final lateRevenue = funnel['late'] ?? 0.0;
    final averageTicket = summary['averageTicket'] ?? 0.0;

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 40),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // KPI Grid
          _buildAnimatedWidget(
            delay: 0,
            child: GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 1.3,
              children: [
                _buildKpiCard('Recebido', received, Colors.greenAccent, Icons.trending_up),
                _buildKpiCard('Previsão', expected, Colors.blueAccent, Icons.analytics_outlined),
                _buildKpiCard('Atrasado', lateRevenue, Colors.redAccent, Icons.warning_amber_outlined),
                _buildKpiCard('Ticket Médio', averageTicket, Colors.purpleAccent, Icons.confirmation_number_outlined),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Breakdown section
          if (byType.isNotEmpty) ...[
            _buildAnimatedWidget(
              delay: 100,
              child: const Padding(
                padding: EdgeInsets.only(left: 4, bottom: 8),
                child: Text('RECEITAS POR TIPO', style: TextStyle(color: Colors.white54, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1.2)),
              ),
            ),
            _buildAnimatedWidget(
              delay: 150,
              child: _buildGlassCard(
                child: Column(
                  children: byType.map<Widget>((item) {
                    final label = item['label'] ?? 'Outros';
                    final received = item['received'] ?? 0.0;
                    return _buildBreakdownRow(label, received, Colors.blueAccent);
                  }).toList(),
                ),
              ),
            ),
            const SizedBox(height: 24),
          ],

          // Method Breakdown
          if (byMethod.isNotEmpty) ...[
            _buildAnimatedWidget(
              delay: 200,
              child: const Padding(
                padding: EdgeInsets.only(left: 4, bottom: 8),
                child: Text('MÉTODOS DE PAGAMENTO', style: TextStyle(color: Colors.white54, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1.2)),
              ),
            ),
            _buildAnimatedWidget(
              delay: 250,
              child: _buildGlassCard(
                child: Column(
                  children: byMethod.map<Widget>((item) {
                    final label = item['label'] ?? 'Outros';
                    final received = item['received'] ?? 0.0;
                    return _buildBreakdownRow(label, received, Colors.greenAccent);
                  }).toList(),
                ),
              ),
            ),
            const SizedBox(height: 24),
          ],

          // Insights list
          if (insights.isNotEmpty) ...[
            _buildAnimatedWidget(
              delay: 300,
              child: const Padding(
                padding: EdgeInsets.only(left: 4, bottom: 8),
                child: Text('INSIGHTS E RECOMENDAÇÕES', style: TextStyle(color: Colors.white54, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1.2)),
              ),
            ),
            ...insights.asMap().entries.map((entry) => _buildAnimatedWidget(
                  delay: 350 + (entry.key * 50),
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _buildGlassCard(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                      child: Material(color: Colors.transparent, child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.amberAccent.withValues(alpha: 0.1),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.lightbulb_outline, color: Colors.amberAccent, size: 20),
                        ),
                        title: Text(entry.value.toString(), style: const TextStyle(color: Colors.white70, fontSize: 13)),
                      )),
                    ),
                  ),
                )),
            const SizedBox(height: 24),
          ],

          // History Section
          _buildAnimatedWidget(
            delay: 500,
            child: const Padding(
              padding: EdgeInsets.only(left: 4, bottom: 8),
              child: Text('EVOLUÇÃO MENSAL', style: TextStyle(color: Colors.white54, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1.2)),
            ),
          ),
          _buildAnimatedWidget(
            delay: 550,
            child: _buildEvolutionChart(history),
          ),
          const SizedBox(height: 24),

          // History List
          _buildAnimatedWidget(
            delay: 600,
            child: const Padding(
              padding: EdgeInsets.only(left: 4, bottom: 8),
              child: Text('HISTÓRICO DETALHADO (6 MESES)', style: TextStyle(color: Colors.white54, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1.2)),
            ),
          ),
          _buildAnimatedWidget(
            delay: 650,
            child: _buildGlassCard(
              child: Column(
                children: history.map((hist) {
                  final monthLabel = hist['label'] ?? '';
                  final total = hist['total'] ?? 0.0;
                  final isCurrent = hist['isCurrent'] ?? false;

                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10.0),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          monthLabel,
                          style: TextStyle(
                            color: isCurrent ? Colors.white : Colors.white70,
                            fontWeight: isCurrent ? FontWeight.bold : FontWeight.normal,
                            fontSize: 14,
                          ),
                        ),
                        Text(
                          'R\$ ${total.toStringAsFixed(2)}',
                          style: TextStyle(
                            color: isCurrent ? const Color(0xFF00F0FF) : Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEvolutionChart(List<dynamic> history) {
    if (history.isEmpty) return const SizedBox();

    // Reverse history for chronological order in chart if needed
    // Assuming history from API is newest to oldest, we want oldest to newest for the chart x-axis
    final chartData = List.from(history.reversed);

    return _buildGlassCard(
      padding: const EdgeInsets.fromLTRB(16, 24, 24, 12),
      child: SizedBox(
        height: 200,
        child: LineChart(
          LineChartData(
            gridData: const FlGridData(show: false),
            titlesData: FlTitlesData(
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 30,
                  getTitlesWidget: (value, meta) {
                    final int index = value.toInt();
                    if (index < 0 || index >= chartData.length) return const SizedBox();
                    final label = chartData[index]['label'] ?? '';
                    // Show only first 3 letters of month
                    final shortLabel = label.split('/')[0].trim();
                    return SideTitleWidget(
                      axisSide: meta.axisSide,
                      space: 8,
                      child: Text(
                        shortLabel.length > 3 ? shortLabel.substring(0, 3) : shortLabel,
                        style: const TextStyle(color: Colors.white38, fontSize: 10),
                      ),
                    );
                  },
                ),
              ),
              leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            ),
            borderData: FlBorderData(show: false),
            lineBarsData: [
              LineChartBarData(
                spots: chartData.asMap().entries.map((e) {
                  final val = (e.value['total'] is num) ? (e.value['total'] as num).toDouble() : 0.0;
                  return FlSpot(e.key.toDouble(), val);
                }).toList(),
                isCurved: true,
                color: const Color(0xFF00F0FF),
                barWidth: 4,
                isStrokeCapRound: true,
                dotData: FlDotData(
                  show: true,
                  getDotPainter: (spot, percent, barData, index) => FlDotCirclePainter(
                    radius: 4,
                    color: Colors.white,
                    strokeWidth: 2,
                    strokeColor: const Color(0xFF00F0FF),
                  ),
                ),
                belowBarData: BarAreaData(
                  show: true,
                  gradient: LinearGradient(
                    colors: [
                      const Color(0xFF00F0FF).withValues(alpha: 0.3),
                      const Color(0xFF00F0FF).withValues(alpha: 0.0),
                    ],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
                ),
              ),
            ],
            lineTouchData: LineTouchData(
              touchTooltipData: LineTouchTooltipData(
                getTooltipColor: (spot) => const Color(0xFF09090B),
                getTooltipItems: (touchedSpots) {
                  return touchedSpots.map((spot) {
                    return LineTooltipItem(
                      'R\$ ${spot.y.toStringAsFixed(2)}',
                      const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                    );
                  }).toList();
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildGlassCard({required Widget child, EdgeInsets? padding}) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Material(
          color: Colors.white.withValues(alpha: 0.03),
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: padding ?? const EdgeInsets.all(20),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
            ),
            child: child,
          ),
        ),
      ),
    );
  }

  Widget _buildKpiCard(String title, dynamic value, Color color, IconData icon) {
    final double amount = (value is num) ? value.toDouble() : 0.0;

    return _buildGlassCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(title, style: const TextStyle(color: Colors.white60, fontSize: 11, fontWeight: FontWeight.bold)),
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, color: color, size: 14),
              ),
            ],
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              'R\$ ${amount.toStringAsFixed(2)}',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w900,
                letterSpacing: -0.5,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBreakdownRow(String title, dynamic value, Color dotColor) {
    final double amount = (value is num) ? value.toDouble() : 0.0;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
              ),
              const SizedBox(width: 10),
              Text(title, style: const TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.w500)),
            ],
          ),
          Text(
            'R\$ ${amount.toStringAsFixed(2)}',
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
          ),
        ],
      ),
    );
  }
}
