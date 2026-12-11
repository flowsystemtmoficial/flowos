import 'dart:math' as math;
import 'dart:ui';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Composição da receita do mês — donut interativo.
class FinanceMonthCompositionChart extends StatelessWidget {
  final double received;
  final double pending;
  final double late;
  final bool hideValues;
  final Color primaryColor;

  const FinanceMonthCompositionChart({
    super.key,
    required this.received,
    required this.pending,
    required this.late,
    required this.hideValues,
    required this.primaryColor,
  });

  @override
  Widget build(BuildContext context) {
    final total = received + pending + late;
    final hasData = total > 0;

    final sections = hasData
        ? [
            _slice(received, const Color(0xFF00E676), 'Recebido'),
            _slice(pending, primaryColor, 'Pendente'),
            _slice(late, const Color(0xFFFF1744), 'Atrasado'),
          ].where((s) => s.value > 0).toList()
        : [
            PieChartSectionData(
              color: Colors.white12,
              value: 1,
              title: '',
              radius: 22,
            ),
          ];

    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: const Color(0xFF09090B),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.donut_large_rounded, color: primaryColor, size: 18),
                  const SizedBox(width: 8),
                  Text(
                    'Composição do Mês',
                    style: GoogleFonts.outfit(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  SizedBox(
                    width: 130,
                    height: 130,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        PieChart(
                          PieChartData(
                            sectionsSpace: 3,
                            centerSpaceRadius: 38,
                            startDegreeOffset: -90,
                            sections: sections,
                          ),
                        ),
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              hideValues ? '•••' : _shortCurrency(pending + late),
                              style: GoogleFonts.outfit(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                fontSize: 15,
                              ),
                            ),
                            Text(
                              'a receber',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.45),
                                fontSize: 10,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      children: [
                        _legendRow(
                          'Recebido',
                          received,
                          total,
                          const Color(0xFF00E676),
                          hideValues,
                        ),
                        const SizedBox(height: 10),
                        _legendRow(
                          'Pendente',
                          pending,
                          total,
                          primaryColor,
                          hideValues,
                        ),
                        const SizedBox(height: 10),
                        _legendRow(
                          'Atrasado',
                          late,
                          total,
                          const Color(0xFFFF1744),
                          hideValues,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  PieChartSectionData _slice(double value, Color color, String _) {
    return PieChartSectionData(
      color: color,
      value: value,
      title: '',
      radius: 22,
    );
  }

  Widget _legendRow(
    String label,
    double value,
    double total,
    Color color,
    bool hide,
  ) {
    final pct = total > 0 ? (value / total * 100) : 0.0;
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
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                label,
                style: const TextStyle(color: Colors.white70, fontSize: 11),
              ),
            ),
            Text(
              hide ? '••%' : '${pct.toStringAsFixed(0)}%',
              style: TextStyle(
                color: color,
                fontSize: 11,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Padding(
          padding: const EdgeInsets.only(left: 14),
          child: Text(
            hide ? 'R\$ ••••' : _currency(value),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    );
  }

  static String _currency(double v) =>
      'R\$ ${v.toStringAsFixed(2).replaceAll('.', ',')}';

  static String _shortCurrency(double v) {
    if (v >= 1000) return 'R\$ ${(v / 1000).toStringAsFixed(1)}k';
    return _currency(v);
  }
}

/// Gauge semicircular — taxa de arrecadação do mês.
class FinanceCollectionGauge extends StatelessWidget {
  final double received;
  final double expected;
  final bool hideValues;
  final Color primaryColor;

  const FinanceCollectionGauge({
    super.key,
    required this.received,
    required this.expected,
    required this.hideValues,
    required this.primaryColor,
  });

  @override
  Widget build(BuildContext context) {
    final rate = expected > 0 ? (received / expected).clamp(0.0, 1.0) : 0.0;
    final pct = (rate * 100).round();
    final gaugeColor = pct >= 80
        ? const Color(0xFF00E676)
        : pct >= 50
            ? primaryColor
            : const Color(0xFFFF1744);

    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: const Color(0xFF09090B),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.speed_rounded, color: gaugeColor, size: 18),
                  const SizedBox(width: 8),
                  Text(
                    'Taxa de Arrecadação',
                    style: GoogleFonts.outfit(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 120,
                width: double.infinity,
                child: CustomPaint(
                  painter: _GaugePainter(
                    progress: rate,
                    color: gaugeColor,
                    trackColor: Colors.white.withValues(alpha: 0.08),
                  ),
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 36),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            hideValues ? '••%' : '$pct%',
                            style: GoogleFonts.outfit(
                              color: Colors.white,
                              fontSize: 32,
                              fontWeight: FontWeight.w800,
                              height: 1,
                            ),
                          ),
                          Text(
                            _statusLabel(pct),
                            style: TextStyle(
                              color: gaugeColor,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _miniStat(
                    'Recebido',
                    hideValues ? '••••' : _fmt(received),
                    const Color(0xFF00E676),
                  ),
                  _miniStat(
                    'Previsto',
                    hideValues ? '••••' : _fmt(expected),
                    Colors.white54,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _statusLabel(int pct) {
    if (pct >= 90) return 'Excelente';
    if (pct >= 70) return 'No caminho';
    if (pct >= 40) return 'Atenção';
    return 'Crítico';
  }

  Widget _miniStat(String label, String value, Color color) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: Colors.white38, fontSize: 10)),
        Text(
          value,
          style: TextStyle(
            color: color,
            fontSize: 12,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }

  static String _fmt(double v) => 'R\$ ${v.toStringAsFixed(0)}';
}

class _GaugePainter extends CustomPainter {
  final double progress;
  final Color color;
  final Color trackColor;

  _GaugePainter({
    required this.progress,
    required this.color,
    required this.trackColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height * 0.85);
    final radius = math.min(size.width, size.height) * 0.42;
    const startAngle = math.pi;
    const sweep = math.pi;

    final track = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 12
      ..strokeCap = StrokeCap.round;

    final fill = Paint()
      ..shader = SweepGradient(
        colors: [color.withValues(alpha: 0.4), color],
        startAngle: startAngle,
        endAngle: startAngle + sweep,
      ).createShader(Rect.fromCircle(center: center, radius: radius))
      ..style = PaintingStyle.stroke
      ..strokeWidth = 12
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      startAngle,
      sweep,
      false,
      track,
    );
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      startAngle,
      sweep * progress,
      false,
      fill,
    );
  }

  @override
  bool shouldRepaint(covariant _GaugePainter old) =>
      old.progress != progress || old.color != color;
}

/// Barras horizontais — inadimplência vs pendências.
class FinanceDelinquencySplitChart extends StatelessWidget {
  final int pendingCount;
  final int lateCount;
  final double pendingAmount;
  final double lateAmount;
  final Color primaryColor;

  const FinanceDelinquencySplitChart({
    super.key,
    required this.pendingCount,
    required this.lateCount,
    required this.pendingAmount,
    required this.lateAmount,
    required this.primaryColor,
  });

  @override
  Widget build(BuildContext context) {
    final totalAmount = pendingAmount + lateAmount;
    final pendingFlex = totalAmount > 0 ? pendingAmount / totalAmount : 0.5;
    final lateFlex = totalAmount > 0 ? lateAmount / totalAmount : 0.5;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.compare_arrows_rounded, color: primaryColor, size: 16),
            const SizedBox(width: 6),
            const Text(
              'Pendente vs Atrasado',
              style: TextStyle(
                color: Colors.white70,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: SizedBox(
            height: 10,
            child: Row(
              children: [
                if (pendingAmount > 0)
                  Expanded(
                    flex: (pendingFlex * 100).round().clamp(1, 100),
                    child: Container(color: primaryColor),
                  ),
                if (lateAmount > 0)
                  Expanded(
                    flex: (lateFlex * 100).round().clamp(1, 100),
                    child: Container(color: const Color(0xFFFF1744)),
                  ),
                if (totalAmount == 0)
                  Expanded(child: Container(color: Colors.white12)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _chip(
                label: 'Pendentes',
                count: pendingCount,
                color: primaryColor,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _chip(
                label: 'Atrasados',
                count: lateCount,
                color: const Color(0xFFFF1744),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _chip({required String label, required int count, required Color color}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(color: Colors.white60, fontSize: 11),
            ),
          ),
          Text(
            '$count',
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.bold,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }
}

/// Histórico em barras com destaque no mês atual.
class FinanceHistoryBarChart extends StatelessWidget {
  final List<dynamic> history;
  final Color primaryColor;
  final bool hideValues;

  const FinanceHistoryBarChart({
    super.key,
    required this.history,
    required this.primaryColor,
    required this.hideValues,
  });

  @override
  Widget build(BuildContext context) {
    if (history.isEmpty) {
      return const SizedBox(
        height: 180,
        child: Center(
          child: Text(
            'Sem histórico disponível',
            style: TextStyle(color: Colors.white38),
          ),
        ),
      );
    }

    final chartData = List<dynamic>.from(history.reversed);
    final maxVal = chartData.fold<double>(
      0,
      (m, e) => math.max(
        m,
        (e['total'] is num) ? (e['total'] as num).toDouble() : 0.0,
      ),
    );

    return SizedBox(
      height: 220,
      child: BarChart(
        BarChartData(
          alignment: BarChartAlignment.spaceAround,
          maxY: maxVal > 0 ? maxVal * 1.25 : 100,
          barTouchData: BarTouchData(
            touchTooltipData: BarTouchTooltipData(
              getTooltipColor: (_) => const Color(0xFF141414),
              tooltipBorder: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
              getTooltipItem: (group, groupIndex, rod, rodIndex) {
                final item = chartData[group.x.toInt()];
                final label = item['label']?.toString() ?? '';
                final total = (item['total'] is num)
                    ? (item['total'] as num).toDouble()
                    : 0.0;
                return BarTooltipItem(
                  '$label\n${hideValues ? 'R\$ ••••' : 'R\$ ${total.toStringAsFixed(0)}'}',
                  TextStyle(
                    color: primaryColor,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                );
              },
            ),
          ),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 28,
                getTitlesWidget: (value, meta) {
                  final i = value.toInt();
                  if (i < 0 || i >= chartData.length) return const SizedBox();
                  final label = chartData[i]['label']?.toString() ?? '';
                  final short = label.split('/').first.trim();
                  return SideTitleWidget(
                    axisSide: meta.axisSide,
                    space: 6,
                    child: Text(
                      short.length > 3 ? short.substring(0, 3) : short,
                      style: TextStyle(
                        color: (chartData[i]['isCurrent'] == true)
                            ? primaryColor
                            : Colors.white38,
                        fontSize: 10,
                        fontWeight: (chartData[i]['isCurrent'] == true)
                            ? FontWeight.bold
                            : FontWeight.normal,
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          gridData: FlGridData(
            show: true,
            drawVerticalLine: false,
            horizontalInterval: maxVal > 0 ? maxVal / 4 : 25,
            getDrawingHorizontalLine: (_) => FlLine(
              color: Colors.white.withValues(alpha: 0.05),
              strokeWidth: 1,
            ),
          ),
          borderData: FlBorderData(show: false),
          barGroups: chartData.asMap().entries.map((e) {
            final total = (e.value['total'] is num)
                ? (e.value['total'] as num).toDouble()
                : 0.0;
            final isCurrent = e.value['isCurrent'] == true;
            final barColor = isCurrent ? primaryColor : primaryColor.withValues(alpha: 0.45);

            return BarChartGroupData(
              x: e.key,
              barRods: [
                BarChartRodData(
                  toY: total,
                  width: 18,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
                  gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    colors: [
                      barColor.withValues(alpha: 0.3),
                      barColor,
                    ],
                  ),
                ),
              ],
            );
          }).toList(),
        ),
      ),
    );
  }
}

/// Funil visual — da previsão ao recebido.
class FinanceRevenueFunnelChart extends StatelessWidget {
  final double expected;
  final double received;
  final double pending;
  final double late;
  final bool hideValues;
  final Color primaryColor;

  const FinanceRevenueFunnelChart({
    super.key,
    required this.expected,
    required this.received,
    required this.pending,
    required this.late,
    required this.hideValues,
    required this.primaryColor,
  });

  @override
  Widget build(BuildContext context) {
    final steps = [
      _FunnelStep('Previsão', expected, primaryColor.withValues(alpha: 0.35), 1.0),
      _FunnelStep('Recebido', received, const Color(0xFF00E676), 0.82),
      _FunnelStep('Pendente', pending, primaryColor, 0.64),
      _FunnelStep('Atrasado', late, const Color(0xFFFF1744), 0.46),
    ];

    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: const Color(0xFF09090B),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.filter_alt_rounded, color: primaryColor, size: 18),
                  const SizedBox(width: 8),
                  Text(
                    'Funil de Receita',
                    style: GoogleFonts.outfit(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              ...steps.map((step) {
                final ref = expected > 0 ? step.value / expected : 0.0;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            step.label,
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 11,
                            ),
                          ),
                          Text(
                            hideValues
                                ? 'R\$ ••••'
                                : 'R\$ ${step.value.toStringAsFixed(0)}',
                            style: TextStyle(
                              color: step.color,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final width = constraints.maxWidth * step.widthFactor * ref.clamp(0.08, 1.0);
                          return Align(
                            alignment: Alignment.center,
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 600),
                              curve: Curves.easeOutCubic,
                              height: 22,
                              width: math.max(width, 24),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(6),
                                gradient: LinearGradient(
                                  colors: [
                                    step.color.withValues(alpha: 0.5),
                                    step.color,
                                  ],
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: step.color.withValues(alpha: 0.25),
                                    blurRadius: 8,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                );
              }),
            ],
          ),
        ),
      ),
    );
  }
}

class _FunnelStep {
  final String label;
  final double value;
  final Color color;
  final double widthFactor;

  const _FunnelStep(this.label, this.value, this.color, this.widthFactor);
}
