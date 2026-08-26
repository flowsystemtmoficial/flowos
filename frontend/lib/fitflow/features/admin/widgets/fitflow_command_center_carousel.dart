import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:go_router/go_router.dart';
import 'package:fl_chart/fl_chart.dart';
import '../../../core/config/client_config.dart';
import '../../../../core/widgets/glass_container.dart';
import '../../../core/auth/auth_provider.dart';
import '../../../core/providers/providers.dart';
import '../../../core/widgets/app_shimmer.dart';

final fitflowCommandCenterStatsProvider = FutureProvider.autoDispose<Map<String, dynamic>>((ref) async {
  final repository = ref.watch(memberRepositoryProvider);
  final authNotifier = ref.watch(authNotifierProvider.notifier);
  final token = await authNotifier.authService.getToken();
  if (token == null) throw Exception('Sessão expirada. Faça login novamente.');
  return repository.getDashboardStats(token: token);
});

final fitflowFinancialReportProvider = FutureProvider.autoDispose<Map<String, dynamic>>((ref) async {
  final repository = ref.watch(memberRepositoryProvider);
  final authNotifier = ref.watch(authNotifierProvider.notifier);
  final token = await authNotifier.authService.getToken();
  if (token == null) throw Exception('Sessão expirada. Faça login novamente.');
  
  final now = DateTime.now();
  final referenceMonth = "${now.year}-${now.month.toString().padLeft(2, '0')}";
  
  return repository.getFinancialReport(
    token: token,
    referenceMonth: referenceMonth,
    historyMonths: 6,
  );
});

class FitflowCommandCenterCarousel extends ConsumerStatefulWidget {
  const FitflowCommandCenterCarousel({super.key});

  @override
  ConsumerState<FitflowCommandCenterCarousel> createState() => _FitflowCommandCenterCarouselState();
}

class _FitflowCommandCenterCarouselState extends ConsumerState<FitflowCommandCenterCarousel> {
  late final ScrollController _scrollController;
  Timer? _autoScrollTimer;
  bool _isUserInteracting = false;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
    _startAutoScroll();
  }

  @override
  void dispose() {
    _autoScrollTimer?.cancel();
    _scrollController.dispose();
    super.dispose();
  }

  void _startAutoScroll() {
    _autoScrollTimer?.cancel();
    _autoScrollTimer = Timer.periodic(const Duration(seconds: 4), (timer) {
      if (_isUserInteracting) return;
      if (!_scrollController.hasClients) return;

      final maxScroll = _scrollController.position.maxScrollExtent;
      if (maxScroll <= 0) return;

      final currentScroll = _scrollController.offset;
      const double step = 336.0; // 320 card width + 16 margin

      double target;
      if (currentScroll >= maxScroll - 20) {
        target = 0.0;
      } else {
        int currentIndex = (currentScroll / step).round();
        target = (currentIndex + 1) * step;
        if (target > maxScroll) {
          target = maxScroll;
        }
      }

      _scrollController.animateTo(
        target,
        duration: const Duration(milliseconds: 800),
        curve: Curves.easeInOutCubic,
      );
    });
  }

  void _onUserInteractionStarted() {
    if (!_isUserInteracting) {
      setState(() {
        _isUserInteracting = true;
      });
      _autoScrollTimer?.cancel();
    }
  }

  void _onUserInteractionEnded() {
    if (_isUserInteracting) {
      setState(() {
        _isUserInteracting = false;
      });
      _autoScrollTimer?.cancel();
      Future.delayed(const Duration(seconds: 6), () {
        if (mounted && !_isUserInteracting) {
          _startAutoScroll();
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final statsAsync = ref.watch(fitflowCommandCenterStatsProvider);
    final reportAsync = ref.watch(fitflowFinancialReportProvider);

    return SizedBox(
      height: 220,
      child: NotificationListener<ScrollNotification>(
        onNotification: (notification) {
          if (notification is ScrollStartNotification) {
            if (notification.dragDetails != null) {
              _onUserInteractionStarted();
            }
          } else if (notification is ScrollEndNotification) {
            _onUserInteractionEnded();
          }
          return false;
        },
        child: ListView(
          controller: _scrollController,
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 20.0),
          children: [
            // CARD 1: Diagnóstico Operacional
            statsAsync.when(
              data: (stats) => _buildOperationalCard(context, stats),
              loading: () => _buildCardShimmer(),
              error: (err, stack) => _buildCardError('Erro ao carregar diagnóstico'),
            ),

            // CARD 2: Distribuição Financeira (Pizza)
            statsAsync.when(
              data: (stats) => _buildFinancialPieCard(context, stats),
              loading: () => _buildCardShimmer(),
              error: (err, stack) => _buildCardError('Erro ao carregar financeiro'),
            ),

            // CARD 3: Evolução Financeira (Linha)
            reportAsync.when(
              data: (report) => _buildFinancialLineCard(context, report),
              loading: () => _buildCardShimmer(),
              error: (err, stack) => _buildCardError('Erro ao carregar evolução'),
            ),

            // CARD 4: Divisão de Alunos por Modalidade
            statsAsync.when(
              data: (stats) => _buildModalityDistributionCard(context, stats),
              loading: () => _buildCardShimmer(),
              error: (err, stack) => _buildCardError('Erro ao carregar modalidades'),
            ),
          ],
        ),
      ),
    );
  }

  // CARD 1: Diagnóstico Operacional Compacto (320x220)
  Widget _buildOperationalCard(BuildContext context, Map<String, dynamic> stats) {
    final active = num.tryParse(stats['activeStudents']?.toString() ?? '0')?.toInt() ?? 0;
    final activeCategories = num.tryParse(stats['activeCategories']?.toString() ?? '0')?.toInt() ?? 0;
    final lateStudents = num.tryParse(stats['lateStudents']?.toString() ?? '0')?.toInt() ?? 0;
    final pendingStudents = num.tryParse(stats['pendingStudents']?.toString() ?? '0')?.toInt() ?? 0;

    final total = active + lateStudents;
    final double efficiencyRate = total > 0 ? (active / total) * 100 : 100.0;

    Color healthColor;
    if (efficiencyRate >= 90) {
      healthColor = ClientConfig.primaryColor; // Cor primária do cliente (Excelente)
    } else if (efficiencyRate >= 75) {
      healthColor = const Color(0xFFFFB300); // Amber (Estável)
    } else {
      healthColor = const Color(0xFFEF4444); // Vermelho (Crítico)
    }

    String insightText;
    IconData insightIcon;
    if (lateStudents > 0) {
      insightText = 'Há $lateStudents alunos suspensos por atraso.';
      insightIcon = Icons.notification_important_outlined;
    } else if (pendingStudents > 0) {
      insightText = 'Há $pendingStudents cadastros pendentes de aprovação.';
      insightIcon = Icons.hourglass_empty_rounded;
    } else {
      insightText = 'Saúde operacional perfeita na academia!';
      insightIcon = Icons.stars_outlined;
    }

    return Container(
      width: 320,
      margin: const EdgeInsets.only(right: 16),
      child: GlassContainer(
        borderRadius: BorderRadius.circular(24),
        mobileWebBgColor: const Color(0xFF16161C),
        nativeBgColor: const Color(0xFF16161C).withValues(alpha: 0.85),
        blurSigma: 12.0,
        border: Border.all(
          color: ClientConfig.primaryColor.withValues(alpha: 0.15),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.35),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Icon(Icons.analytics_outlined, color: ClientConfig.primaryColor, size: 16),
                    const SizedBox(width: 8),
                    Text(
                      'DIAGNÓSTICO DA ACADEMIA',
                      style: GoogleFonts.inter(
                        color: Colors.white70,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.0,
                      ),
                    ),
                  ],
                ),
                SizedBox(
                  width: 36,
                  height: 36,
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: CircularProgressIndicator(
                          value: efficiencyRate / 100,
                          strokeWidth: 4,
                          backgroundColor: Colors.white.withValues(alpha: 0.05),
                          valueColor: AlwaysStoppedAnimation<Color>(healthColor),
                        ),
                      ),
                      Center(
                        child: Text(
                          '${efficiencyRate.toStringAsFixed(0)}%',
                          style: GoogleFonts.outfit(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _buildMiniMetric(
                        label: 'Ativos',
                        value: '$active',
                        color: ClientConfig.primaryColor,
                        icon: Icons.people_alt_outlined,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _buildMiniMetric(
                        label: 'Modalidades',
                        value: '$activeCategories',
                        color: const Color(0xFFFFB300), // Amber
                        icon: Icons.fitness_center_outlined,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: _buildMiniMetric(
                        label: 'Inadimplentes',
                        value: '$lateStudents',
                        color: const Color(0xFFEF4444),
                        icon: Icons.warning_amber_rounded,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _buildMiniMetric(
                        label: 'Pendentes',
                        value: '$pendingStudents',
                        color: const Color(0xFFFF8F00), // Amber escuro
                        icon: Icons.hourglass_empty_rounded,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: healthColor.withValues(alpha: 0.04),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: healthColor.withValues(alpha: 0.1),
                  width: 0.8,
                ),
              ),
              child: Row(
                children: [
                  Icon(insightIcon, color: healthColor, size: 14),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      insightText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        color: Colors.white70,
                        fontSize: 9,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  Icon(Icons.chevron_right_rounded, color: healthColor, size: 12),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMiniMetric({
    required String label,
    required String value,
    required Color color,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.015),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.04),
          width: 0.8,
        ),
      ),
      child: Row(
        children: [
          Icon(icon, color: color.withValues(alpha: 0.6), size: 12),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  value,
                  style: GoogleFonts.outfit(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    color: Colors.white38,
                    fontSize: 8,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // CARD 2: Distribuição Financeira / Pizza (320x220)
  Widget _buildFinancialPieCard(BuildContext context, Map<String, dynamic> stats) {
    final received = num.tryParse(stats['receivedRevenue']?.toString() ?? '0')?.toDouble() ?? 0.0;
    final pending = num.tryParse(stats['pendingRevenue']?.toString() ?? '0')?.toDouble() ?? 0.0;
    final late = num.tryParse(stats['lateRevenue']?.toString() ?? '0')?.toDouble() ?? 0.0;
    final cancelled = num.tryParse(stats['cancelledRevenue']?.toString() ?? '0')?.toDouble() ?? 0.0;
    final estimated = num.tryParse(stats['estimatedRevenue']?.toString() ?? '0')?.toDouble() ?? 0.0;

    final total = received + pending + late + cancelled;
    final bool isEmpty = total == 0.0;

    final List<PieChartSectionData> sections = isEmpty
        ? [
            PieChartSectionData(
              color: Colors.white12,
              value: 1,
              title: '',
              radius: 12,
            ),
          ]
        : [
            if (received > 0)
              PieChartSectionData(
                color: const Color(0xFF10B981), // Verde
                value: received,
                title: '',
                radius: 12,
              ),
            if (pending > 0)
              PieChartSectionData(
                color: const Color(0xFFFFB300), // Amarelo
                value: pending,
                title: '',
                radius: 12,
              ),
            if (late > 0)
              PieChartSectionData(
                color: const Color(0xFFEF4444), // Vermelho
                value: late,
                title: '',
                radius: 12,
              ),
            if (cancelled > 0)
              PieChartSectionData(
                color: const Color(0xFF6B7280), // Cinza
                value: cancelled,
                title: '',
                radius: 12,
              ),
          ];

    return Container(
      width: 320,
      margin: const EdgeInsets.only(right: 16),
      child: GlassContainer(
        borderRadius: BorderRadius.circular(24),
        mobileWebBgColor: const Color(0xFF16161C),
        nativeBgColor: const Color(0xFF16161C).withValues(alpha: 0.85),
        blurSigma: 12.0,
        border: Border.all(
          color: ClientConfig.primaryColor.withValues(alpha: 0.15),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.35),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Icon(Icons.pie_chart_outline, color: ClientConfig.primaryColor, size: 16),
                    const SizedBox(width: 8),
                    Text(
                      'DISTRIBUIÇÃO FINANCEIRA / MÊS',
                      style: GoogleFonts.inter(
                        color: Colors.white70,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.0,
                      ),
                    ),
                  ],
                ),
                GestureDetector(
                  onTap: () => context.push('/admin/financeiro'),
                  child: Icon(Icons.arrow_forward_rounded, color: ClientConfig.primaryColor, size: 16),
                ),
              ],
            ),
            Row(
              children: [
                SizedBox(
                  width: 84,
                  height: 84,
                  child: PieChart(
                    PieChartData(
                      sectionsSpace: 2,
                      centerSpaceRadius: 26,
                      sections: sections,
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _buildPieLegend('Recebido', received, const Color(0xFF10B981)),
                      const SizedBox(height: 4),
                      _buildPieLegend('Pendente', pending, const Color(0xFFFFB300)),
                      const SizedBox(height: 4),
                      _buildPieLegend('Atrasado', late, const Color(0xFFEF4444)),
                      const SizedBox(height: 4),
                      _buildPieLegend('Cancelado', cancelled, const Color(0xFF6B7280)),
                    ],
                  ),
                ),
              ],
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Faturamento Estimado:',
                  style: GoogleFonts.inter(
                    color: Colors.white38,
                    fontSize: 9,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                Text(
                  _formatCurrency(estimated),
                  style: GoogleFonts.outfit(
                    color: const Color(0xFF10B981),
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPieLegend(String label, double value, Color color) {
    return Row(
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            label,
            style: GoogleFonts.inter(
              color: Colors.white60,
              fontSize: 9,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        Text(
          _formatCurrency(value),
          style: GoogleFonts.outfit(
            color: Colors.white70,
            fontSize: 9,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }

  // CARD 3: Evolução Financeira / Gráfico de Linha (320x220)
  Widget _buildFinancialLineCard(BuildContext context, Map<String, dynamic> report) {
    final historyList = report['history'] as List<dynamic>? ?? [];

    if (historyList.isEmpty) {
      return Container(
        width: 320,
        margin: const EdgeInsets.only(right: 16),
        child: GlassContainer(
          borderRadius: BorderRadius.circular(24),
          mobileWebBgColor: const Color(0xFF16161C),
          nativeBgColor: const Color(0xFF16161C).withValues(alpha: 0.85),
          blurSigma: 12.0,
          border: Border.all(
            color: ClientConfig.primaryColor.withValues(alpha: 0.15),
            width: 1.5,
          ),
          padding: const EdgeInsets.all(16),
          child: Center(
            child: Text(
              'Sem dados históricos para exibir',
              style: GoogleFonts.inter(color: Colors.white38, fontSize: 11),
            ),
          ),
        ),
      );
    }

    final spots = historyList.asMap().entries.map((e) {
      final val = (e.value['total'] is num) ? (e.value['total'] as num).toDouble() : 0.0;
      return FlSpot(e.key.toDouble(), val);
    }).toList();

    double maxVal = 100.0;
    double periodTotal = 0.0;
    for (final spot in spots) {
      periodTotal += spot.y;
      if (spot.y > maxVal) {
        maxVal = spot.y;
      }
    }
    final maxY = maxVal * 1.15;

    return Container(
      width: 320,
      margin: const EdgeInsets.only(right: 16),
      child: GlassContainer(
        borderRadius: BorderRadius.circular(24),
        mobileWebBgColor: const Color(0xFF16161C),
        nativeBgColor: const Color(0xFF16161C).withValues(alpha: 0.85),
        blurSigma: 12.0,
        border: Border.all(
          color: ClientConfig.primaryColor.withValues(alpha: 0.15),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.35),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            // Header do Card
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Icon(Icons.trending_up_rounded, color: ClientConfig.primaryColor, size: 16),
                    const SizedBox(width: 8),
                    Text(
                      'EVOLUÇÃO FINANCEIRA (6M)',
                      style: GoogleFonts.inter(
                        color: Colors.white70,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.0,
                      ),
                    ),
                  ],
                ),
                GestureDetector(
                  onTap: () => context.push('/admin/painel/metricas'),
                  child: Icon(Icons.arrow_forward_rounded, color: ClientConfig.primaryColor, size: 16),
                ),
              ],
            ),

            // Gráfico de Linha (Sparkline)
            SizedBox(
              height: 94,
              child: LineChart(
                LineChartData(
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    getDrawingHorizontalLine: (value) {
                      return FlLine(
                        color: Colors.white.withValues(alpha: 0.05),
                        strokeWidth: 1,
                      );
                    },
                  ),
                  titlesData: FlTitlesData(
                    show: true,
                    rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 22,
                        interval: 1,
                        getTitlesWidget: (value, meta) {
                          final int index = value.toInt();
                          if (index < 0 || index >= historyList.length) return const SizedBox();
                          final label = historyList[index]['label'] ?? '';
                          final shortLabel = label.split('/')[0].trim();
                          return SideTitleWidget(
                            axisSide: meta.axisSide,
                            space: 4,
                            child: Text(
                              shortLabel,
                              style: const TextStyle(
                                color: Colors.white38,
                                fontSize: 8,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  borderData: FlBorderData(show: false),
                  lineTouchData: LineTouchData(
                    touchTooltipData: LineTouchTooltipData(
                      getTooltipColor: (touchedSpot) => const Color(0xFF231F1C),
                      getTooltipItems: (List<LineBarSpot> touchedSpots) {
                        return touchedSpots.map((LineBarSpot touchedSpot) {
                          return LineTooltipItem(
                            _formatCurrency(touchedSpot.y),
                            const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 10,
                            ),
                          );
                        }).toList();
                      },
                    ),
                  ),
                  maxY: maxY,
                  minY: 0,
                  lineBarsData: [
                    LineChartBarData(
                      spots: spots,
                      isCurved: true,
                      color: ClientConfig.primaryColor,
                      barWidth: 2.5,
                      isStrokeCapRound: true,
                      dotData: FlDotData(
                        show: true,
                        getDotPainter: (spot, percent, barData, index) => FlDotCirclePainter(
                          radius: 3.5,
                          color: ClientConfig.primaryColor,
                          strokeWidth: 1.5,
                          strokeColor: Colors.white,
                        ),
                      ),
                      belowBarData: BarAreaData(
                        show: true,
                        color: ClientConfig.primaryColor.withValues(alpha: 0.1),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Rodapé do Card
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Total Recebido no Período:',
                  style: GoogleFonts.inter(
                    color: Colors.white38,
                    fontSize: 9,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                Text(
                  _formatCurrency(periodTotal),
                  style: GoogleFonts.outfit(
                    color: ClientConfig.primaryColor,
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _formatCurrency(double value) {
    final parts = value.toStringAsFixed(2).split('.');
    final whole = parts[0];
    final decimal = parts[1];
    
    final sb = StringBuffer();
    int count = 0;
    for (int i = whole.length - 1; i >= 0; i--) {
      sb.write(whole[i]);
      count++;
      if (count == 3 && i > 0) {
        sb.write('.');
        count = 0;
      }
    }
    final reversedWhole = sb.toString().split('').reversed.join('');
    return 'R\$ $reversedWhole,$decimal';
  }

  // SKELETON
  Widget _buildCardShimmer() {
    return Container(
      width: 320,
      margin: const EdgeInsets.only(right: 16),
      child: const AppShimmer(
        width: 320,
        height: 220,
        borderRadius: 24,
      ),
    );
  }



  // ERROR PLACEHOLDER
  Widget _buildCardError(String message) {
    return Container(
      width: 320,
      margin: const EdgeInsets.only(right: 16),
      child: GlassContainer(
        borderRadius: BorderRadius.circular(24),
        mobileWebBgColor: const Color(0xFF1C1212),
        nativeBgColor: const Color(0xFF1C1212).withValues(alpha: 0.85),
        blurSigma: 12.0,
        border: Border.all(color: Colors.redAccent.withValues(alpha: 0.25), width: 1.5),
        padding: const EdgeInsets.all(16),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off_rounded, color: Colors.redAccent, size: 28),
              const SizedBox(height: 12),
              Text(
                message,
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(
                  color: Colors.white70,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),
              IconButton(
                icon: Icon(Icons.refresh_rounded, color: ClientConfig.primaryColor, size: 18),
                onPressed: () {
                  ref.invalidate(fitflowCommandCenterStatsProvider);
                  ref.invalidate(fitflowFinancialReportProvider);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  // CARD 4: Divisão de Alunos por Modalidade (320x220)
  Widget _buildModalityDistributionCard(BuildContext context, Map<String, dynamic> stats) {
    final List<dynamic> categories = stats['studentsByCategory'] ?? [];
    
    int maxCount = 0;
    for (var cat in categories) {
      final count = (cat['count'] as num?)?.toInt() ?? 0;
      if (count > maxCount) maxCount = count;
    }

    final hasData = categories.isNotEmpty && maxCount > 0;

    return Container(
      width: 320,
      margin: const EdgeInsets.only(right: 16),
      child: GlassContainer(
        borderRadius: BorderRadius.circular(24),
        mobileWebBgColor: const Color(0xFF16161C),
        nativeBgColor: const Color(0xFF16161C).withValues(alpha: 0.85),
        blurSigma: 12.0,
        border: Border.all(
          color: ClientConfig.primaryColor.withValues(alpha: 0.15),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.35),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Icon(Icons.category_outlined, color: ClientConfig.primaryColor, size: 16),
                    const SizedBox(width: 8),
                    Text(
                      'ALUNOS POR MODALIDADE',
                      style: GoogleFonts.inter(
                        color: Colors.white70,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.0,
                      ),
                    ),
                  ],
                ),
                GestureDetector(
                  onTap: () => context.push('/admin/academia/turmas'),
                  child: Icon(Icons.arrow_forward_rounded, color: ClientConfig.primaryColor, size: 16),
                ),
              ],
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12.0),
                child: !hasData
                    ? Center(
                        child: Text(
                          'Nenhuma modalidade ativa com alunos',
                          style: GoogleFonts.inter(
                            color: Colors.white38,
                            fontSize: 11,
                          ),
                        ),
                      )
                    : ScrollConfiguration(
                        behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
                        child: ListView.builder(
                          physics: const BouncingScrollPhysics(),
                          shrinkWrap: true,
                          itemCount: categories.length,
                          itemBuilder: (context, index) {
                            final cat = categories[index];
                            final name = cat['categoryName']?.toString() ?? 'Desconhecida';
                            final count = (cat['count'] as num?)?.toInt() ?? 0;
                            final percentage = maxCount > 0 ? count / maxCount : 0.0;
                            
                            final colorList = [
                              ClientConfig.primaryColor,
                              ClientConfig.primaryColor.withValues(alpha: 0.8),
                              ClientConfig.primaryColor.withValues(alpha: 0.6),
                              ClientConfig.primaryColor.withValues(alpha: 0.4),
                              ClientConfig.primaryColor.withValues(alpha: 0.2),
                            ];
                            final barColor = colorList[index % colorList.length];

                            return Padding(
                              padding: const EdgeInsets.only(bottom: 8.0),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Expanded(
                                        child: Text(
                                          name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: GoogleFonts.inter(
                                            color: Colors.white70,
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                      Text(
                                        '$count',
                                        style: GoogleFonts.outfit(
                                          color: Colors.white,
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(4),
                                    child: LinearProgressIndicator(
                                      value: percentage,
                                      minHeight: 4,
                                      backgroundColor: Colors.white.withValues(alpha: 0.05),
                                      valueColor: AlwaysStoppedAnimation<Color>(barColor),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Total de Modalidades:',
                  style: GoogleFonts.inter(
                    color: Colors.white38,
                    fontSize: 9,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                Text(
                  '${categories.length}',
                  style: GoogleFonts.outfit(
                    color: ClientConfig.primaryColor,
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
