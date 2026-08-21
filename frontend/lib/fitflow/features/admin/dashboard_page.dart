import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/auth/auth_provider.dart';
import '../../core/auth/fitflow_localization.dart';
import '../../core/providers/providers.dart';
import '../../core/widgets/animated_background.dart';
import '../../core/widgets/greeting_widget.dart';
import '../../core/widgets/app_shimmer.dart';
import 'widgets/metric_card.dart';
import 'widgets/financial_chart_card.dart';
import 'widgets/strategic_chart_card.dart';
import 'widgets/students_by_category_chart.dart';
import 'widgets/payment_funnel_chart.dart';
import 'widgets/peak_hours_chart.dart';
import 'widgets/gym_occupancy_card.dart';
import 'widgets/business_health_card.dart';
import 'widgets/modality_distribution_card.dart';
import '../../core/providers/visibility_provider.dart';
import '../../core/services/telegram_notification_service.dart';
import 'package:go_router/go_router.dart';

class DashboardPage extends ConsumerStatefulWidget {
  const DashboardPage({super.key});

  @override
  ConsumerState<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends ConsumerState<DashboardPage> with SingleTickerProviderStateMixin {
  bool _isLoading = true;
  Map<String, dynamic>? _stats;
  List<dynamic> _history = [];
  String? _error;
  int _unreadNotificationsCount = 0;
  
  late AnimationController _animationController;

  Future<void> _fetchUnreadCount() async {
    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;
      if (token != null) {
        final count = await client.query('notifications:getUnreadCount', {
          'token': token,
        });
        if (mounted) {
          setState(() {
            _unreadNotificationsCount = (count as num).toInt();
          });
        }
      }
    } catch (e) {
      debugPrint('Error fetching unread notification count: $e');
    }
  }

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 1200),
      vsync: this,
    );
    _fetchStats();
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  Future<void> _fetchStats() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _error = null;
    });

    unawaited(_fetchUnreadCount());

    try {
      final repository = ref.read(memberRepositoryProvider);
      final authProvider = ref.read(authNotifierProvider.notifier);
      
      final token = await authProvider.authService.getToken();
      if (token == null) throw Exception('Sessão expirada. Faça login novamente.');
      
      final stats = await repository.getDashboardStats(token: token);
      
      // Fetch financial report for strategic chart
      List<dynamic> history = [];
      try {
        final token = await authProvider.authService.getToken();
        if (token != null) {
          final now = DateTime.now();
          final referenceMonth = "${now.year}-${now.month.toString().padLeft(2, '0')}";
          final report = await repository.getFinancialReport(
            token: token,
            referenceMonth: referenceMonth,
          );
          history = report['history'] as List<dynamic>? ?? [];
        }
      } catch (e) {
        debugPrint('Error fetching financial history for dashboard: $e');
      }

      if (mounted) {
        setState(() {
          _stats = stats;
          _history = history;
          _isLoading = false;
        });
        unawaited(_animationController.forward(from: 0.0));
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

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authNotifierProvider).currentUser;
    final userName = user?['name'] ?? 'Administrador';
    final loc = ref.watch(fitflowLocalizationProvider);
    final now = DateTime.now();
    final weekdays = ['Segunda-feira', 'Terça-feira', 'Quarta-feira', 'Quinta-feira', 'Sexta-feira', 'Sábado', 'Domingo'];
    final months = ['Janeiro', 'Fevereiro', 'Março', 'Abril', 'Maio', 'Junho', 'Julho', 'Agosto', 'Setembro', 'Outubro', 'Novembro', 'Dezembro'];
    final dateText = '${weekdays[now.weekday - 1]}, ${now.day} de ${months[now.month - 1]} de ${now.year}';
    final hideValues = ref.watch(hideValuesProvider);

    return Scaffold(
      backgroundColor: const Color(0xFF000000),
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        flexibleSpace: ClipRect(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
            child: Container(
              decoration: BoxDecoration(
                color: Colors.transparent,
                border: Border(
                  bottom: BorderSide(
                    color: Colors.white.withValues(alpha: 0.08),
                    width: 1.0,
                  ),
                ),
              ),
            ),
          ),
        ),
        title: const Text(
          'Visão Geral',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            letterSpacing: 0.2,
          ),
        ),
        actions: [
          IconButton(
            icon: _unreadNotificationsCount > 0
                ? Badge(
                    label: Text(
                      _unreadNotificationsCount.toString(),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    backgroundColor: const Color(0xFFFF6D00),
                    child: const Icon(Icons.notifications_outlined, color: Colors.white70),
                  )
                : const Icon(Icons.notifications_outlined, color: Colors.white70),
            onPressed: () {
              context.push('/admin/painel/notificacoes').then((_) {
                _fetchUnreadCount();
              });
            },
          ),
          const SizedBox(width: 8),
          PopupMenuButton<String>(
            offset: const Offset(16, 50),
            color: const Color(0xFF09090B),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
            ),
            onSelected: (value) {
              if (value == 'config') {
                context.push('/admin/perfil/configuracoes/geral');
              } else if (value == 'logout') {
                ref.read(authNotifierProvider.notifier).logout();
              }
            },
            itemBuilder: (BuildContext context) => [
              const PopupMenuItem(
                value: 'config',
                child: Row(
                  children: [
                    Icon(Icons.settings_outlined, color: Colors.white70, size: 20),
                    SizedBox(width: 12),
                    Text('Configurações', style: TextStyle(color: Colors.white)),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'logout',
                child: Row(
                  children: [
                    Icon(Icons.logout, color: Colors.redAccent, size: 20),
                    SizedBox(width: 12),
                    Text('Sair', style: TextStyle(color: Colors.redAccent)),
                  ],
                ),
              ),
            ],
            child: Padding(
              padding: const EdgeInsets.only(right: 16.0),
              child: Center(
                child: Hero(
                  tag: 'admin-avatar-dash',
                  child: Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFFFF6D00).withValues(alpha: 0.3),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: CircleAvatar(
                      radius: 18,
                      backgroundColor: const Color(0xFFFF6D00).withValues(alpha: 0.15),
                      child: user?['ctLogoUrl'] != null && user!['ctLogoUrl'].toString().isNotEmpty
                          ? ClipOval(
                              child: Image.network(
                                user['ctLogoUrl'].toString(),
                                width: double.infinity,
                                height: double.infinity,
                                fit: BoxFit.cover,
                                errorBuilder: (context, error, stackTrace) {
                                  final displayUnitName = user['ctName'] ?? 'Unidade';
                                  return Text(
                                    displayUnitName.toString().isNotEmpty ? displayUnitName.toString().substring(0, 1).toUpperCase() : 'U',
                                    style: const TextStyle(color: Color(0xFFFF6D00), fontWeight: FontWeight.bold, fontSize: 16),
                                  );
                                },
                              ),
                            )
                          : Builder(
                              builder: (context) {
                                final displayUnitName = user?['ctName'] ?? 'Unidade';
                                return Text(
                                  displayUnitName.toString().isNotEmpty ? displayUnitName.toString().substring(0, 1).toUpperCase() : 'U',
                                  style: const TextStyle(color: Color(0xFFFF6D00), fontWeight: FontWeight.bold, fontSize: 16),
                                );
                              }
                            ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: AnimatedBackground(
        child: _isLoading
            ? _buildLoadingState()
            : _error != null
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24.0),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(24),
                              decoration: BoxDecoration(
                                color: const Color(0xFF231F1C),
                                borderRadius: BorderRadius.circular(24),
                                border: Border.all(color: const Color(0x0FFFFFFF)),
                              ),
                              child: Column(
                                children: [
                                  const Icon(Icons.cloud_off_outlined, color: Colors.redAccent, size: 64),
                                  const SizedBox(height: 20),
                                  const Text(
                                    'Ops! Algo deu errado',
                                    style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    _error!,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(color: Colors.white54, fontSize: 14),
                                  ),
                                  const SizedBox(height: 4),
                                  ElevatedButton.icon(
                                    onPressed: _fetchStats,
                                    icon: const Icon(Icons.refresh),
                                    label: const Text('Tentar Novamente'),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: const Color(0xFFFF6D00),
                                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: _fetchStats,
                      color: const Color(0xFFFF6D00),
                      backgroundColor: const Color(0xFF231F1C),
                      child: SingleChildScrollView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: EdgeInsets.fromLTRB(16.0, MediaQuery.of(context).padding.top + kToolbarHeight + 8.0, 16.0, 100.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildAnimatedWidget(
                              delay: 0,
                              child: Text(
                                dateText,
                                style: const TextStyle(
                                  fontSize: 14,
                                  color: Colors.white54,
                                  letterSpacing: 0.3,
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            _buildAnimatedWidget(
                              delay: 50,
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.baseline,
                                textBaseline: TextBaseline.alphabetic,
                                children: [
                                  GreetingWidget(
                                    style: const TextStyle(
                                      fontFamily: 'Montserrat',
                                      fontSize: 28,
                                      fontWeight: FontWeight.w500,
                                      color: Colors.white,
                                      letterSpacing: -0.5,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  ShaderMask(
                                    shaderCallback: (bounds) => const LinearGradient(
                                      colors: [Colors.white, Color(0xFF00F0FF)],
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                    ).createShader(bounds),
                                    child: Text(
                                      '${userName.split(' ').first} 👋',
                                      style: const TextStyle(
                                        fontFamily: 'Montserrat',
                                        fontSize: 28,
                                        fontWeight: FontWeight.w800,
                                        color: Colors.white,
                                        letterSpacing: -0.5,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 16),
                            Builder(
                              builder: (context) {
                                final selectedModalityIndex = ref.watch(modalityIndexProvider);
                                if (selectedModalityIndex == 2) {
                                  return _buildBodybuildingDashboard(context, hideValues);
                                } else if (selectedModalityIndex == 1) {
                                  return _buildMartialArtsDashboard(context, hideValues);
                                } else {
                                  return _buildGeneralDashboard(context, hideValues);
                                }
                              }
                            ),
                          ],
                        ),
                      ),
                    ),
      ),
    );
  }

  Widget _buildGeneralDashboard(BuildContext context, bool hideValues) {
    // Fake data for martial arts vs bodybuilding students for creative dashboard
    final activeStudents = num.tryParse(_stats?['activeStudents']?.toString() ?? '0')?.toInt() ?? 0;
    
    // Arbitrary split for visual demo until real backend is ready (accounting for overlap)
    // Ex: 100 students -> 40 only martial arts, 30 only bodybuilding, 30 both.
    final bothCount = (activeStudents * 0.3).round();
    final martialArtsOnlyCount = (activeStudents * 0.4).round();
    final bodybuildingOnlyCount = activeStudents - bothCount - martialArtsOnlyCount;
    
    // Calculate health score (fake logic for demonstration: 100 - (late / active) * 100)
    final lateStudents = num.tryParse(_stats?['lateStudents']?.toString() ?? '0')?.toInt() ?? 0;
    final healthScore = activeStudents > 0 
        ? (100 - ((lateStudents / activeStudents) * 100)).clamp(0, 100).toInt()
        : 85;

    return Column(
      children: [
        _buildAnimatedWidget(
          delay: 80,
          child: BusinessHealthCard(
            score: healthScore,
            insights: const [
              '📈 A previsão de receita deste mês está 12% superior ao mês passado.',
              '⚠️ Existem alunos com planos a vencer nesta semana.',
            ],
          ),
        ),
        const SizedBox(height: 16),
        _buildAnimatedWidget(
          delay: 100,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final isWide = constraints.maxWidth >= 700;
              return GridView.count(
                padding: EdgeInsets.zero,
                crossAxisCount: isWide ? 4 : 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisSpacing: 16,
                mainAxisSpacing: 16,
                childAspectRatio: isWide ? 1.6 : 1.15,
                children: [
                  MetricCard(
                    title: 'Alunos Totais',
                    value: hideValues ? '•••' : _formatMetricValue(_stats?['activeStudents']),
                    icon: Icons.people_outline,
                    color: const Color(0xFFFFC107),
                    onTap: () {},
                  ),
                  MetricCard(
                    title: 'Receita Est.',
                    value: hideValues ? '•••' : _formatMetricValue(_stats?['estimatedRevenue']), // Use estimated revenue if available or fallback
                    icon: Icons.attach_money,
                    color: Colors.greenAccent,
                    onTap: () {},
                  ),
                  MetricCard(
                    title: 'Inadimplência',
                    value: hideValues ? '•••' : _formatMetricValue(_stats?['lateStudents']),
                    icon: Icons.warning_amber_rounded,
                    color: const Color(0xFFFF3366),
                    onTap: () {},
                  ),
                  MetricCard(
                    title: 'Novos Cadastros',
                    value: hideValues ? '•••' : _formatMetricValue(_stats?['pendingStudents']),
                    icon: Icons.person_add_alt_1,
                    color: const Color(0xFF00F0FF),
                    onTap: () {},
                  ),
                ],
              );
            },
          ),
        ),
        const SizedBox(height: 20),
        LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 700;

            final modalityCard = _buildAnimatedWidget(
              delay: 120,
              child: ModalityDistributionCard(
                martialArtsOnlyCount: martialArtsOnlyCount > 0 ? martialArtsOnlyCount : 40,
                bodybuildingOnlyCount: bodybuildingOnlyCount > 0 ? bodybuildingOnlyCount : 30,
                bothCount: bothCount > 0 ? bothCount : 30,
              ),
            );
            
            final financialCard = _buildAnimatedWidget(
              delay: 140,
              child: FinancialChartCard(stats: _stats),
            );

            if (!isWide) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  modalityCard,
                  const SizedBox(height: 20),
                  financialCard,
                  if (_history.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    _buildAnimatedWidget(
                      delay: 160,
                      child: StrategicChartCard(history: _history),
                    ),
                  ],
                ],
              );
            }

            return Column(
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: modalityCard),
                    const SizedBox(width: 16),
                    Expanded(child: financialCard),
                  ],
                ),
                if (_history.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  _buildAnimatedWidget(
                    delay: 160,
                    child: StrategicChartCard(history: _history),
                  ),
                ],
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _buildMartialArtsDashboard(BuildContext context, bool hideValues) {
    final loc = ref.watch(fitflowLocalizationProvider);
    return Column(
      children: [
        _buildAnimatedWidget(
          delay: 100,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final isWide = constraints.maxWidth >= 700;
              return GridView.count(
                padding: EdgeInsets.zero,
                crossAxisCount: isWide ? 4 : 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisSpacing: 16,
                mainAxisSpacing: 16,
                childAspectRatio: isWide ? 1.6 : 1.15,
                children: [
                  MetricCard(
                    title: 'Alunos Ativos',
                    value: hideValues ? '•••' : _formatMetricValue((num.tryParse(_stats?['activeStudents']?.toString() ?? '0')?.toInt() ?? 0) * 0.7), // 40% + 30%
                    icon: Icons.people_outline,
                    color: const Color(0xFFFFC107),
                    onTap: () {},
                  ),
                  MetricCard(
                    title: '${loc.modalitiesOrClasses} Ativas',
                    value: hideValues ? '•••' : _formatMetricValue(_stats?['activeCategories']),
                    icon: Icons.fitness_center_outlined,
                    color: Colors.greenAccent,
                    onTap: () {},
                  ),
                  MetricCard(
                    title: 'Inadimplentes',
                    value: hideValues ? '•••' : _formatMetricValue(_stats?['lateStudents']),
                    icon: Icons.warning_amber_rounded,
                    color: Colors.orangeAccent,
                    onTap: () {},
                  ),
                  MetricCard(
                    title: 'Pendentes',
                    value: hideValues ? '•••' : _formatMetricValue(_stats?['pendingStudents']),
                    icon: Icons.hourglass_empty_outlined,
                    color: const Color(0xFFFF6D00),
                    onTap: () {},
                  ),
                ],
              );
            },
          ),
        ),
        const SizedBox(height: 20),
        LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 700;

            final financialCard = _buildAnimatedWidget(
              delay: 120,
              child: FinancialChartCard(stats: _stats),
            );

            if (!isWide || _history.isEmpty) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  financialCard,
                  if (_history.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    _buildAnimatedWidget(
                      delay: 140,
                      child: StrategicChartCard(history: _history),
                    ),
                  ],
                  const SizedBox(height: 20),
                  _buildAnimatedWidget(
                    delay: 160,
                    child: PaymentFunnelChart(stats: _stats),
                  ),
                  const SizedBox(height: 20),
                  _buildAnimatedWidget(
                    delay: 180,
                    child: StudentsByCategoryChart(stats: _stats),
                  ),
                ],
              );
            }

            return Column(
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: financialCard),
                    const SizedBox(width: 16),
                    Expanded(
                      child: _buildAnimatedWidget(
                        delay: 140,
                        child: StrategicChartCard(history: _history),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _buildAnimatedWidget(
                        delay: 160,
                        child: PaymentFunnelChart(stats: _stats),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: _buildAnimatedWidget(
                        delay: 180,
                        child: StudentsByCategoryChart(stats: _stats),
                      ),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _buildBodybuildingDashboard(BuildContext context, bool hideValues) {
    return Column(
      children: [
        _buildAnimatedWidget(
          delay: 100,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final isWide = constraints.maxWidth >= 700;
              return GridView.count(
                padding: EdgeInsets.zero,
                crossAxisCount: isWide ? 4 : 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisSpacing: 16,
                mainAxisSpacing: 16,
                childAspectRatio: isWide ? 1.6 : 1.15,
                children: [
                  MetricCard(
                    title: 'Alunos Ativos',
                    value: hideValues ? '•••' : _formatMetricValue((num.tryParse(_stats?['activeStudents']?.toString() ?? '0')?.toInt() ?? 0) * 0.3), // 30% musculação pura
                    icon: Icons.people_outline,
                    color: const Color(0xFFFFC107),
                    onTap: () {},
                  ),
                  MetricCard(
                    title: 'Check-ins Hoje',
                    value: hideValues ? '•••' : '158', // Fake data for now
                    icon: Icons.qr_code_scanner,
                    color: const Color(0xFF00F0FF),
                    onTap: () {},
                  ),
                  MetricCard(
                    title: 'Planos Vencendo',
                    value: hideValues ? '•••' : _formatMetricValue(_stats?['lateStudents']),
                    icon: Icons.warning_amber_rounded,
                    color: Colors.orangeAccent,
                    onTap: () {},
                  ),
                  MetricCard(
                    title: 'Novos Alunos',
                    value: hideValues ? '•••' : _formatMetricValue(_stats?['pendingStudents']),
                    icon: Icons.person_add_alt_1,
                    color: const Color(0xFFFF6D00),
                    onTap: () {},
                  ),
                ],
              );
            },
          ),
        ),
        const SizedBox(height: 20),
        LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 700;

            final occupancyCard = _buildAnimatedWidget(
              delay: 120,
              child: const GymOccupancyCard(currentOccupancy: 68),
            );

            final peakHoursChart = _buildAnimatedWidget(
              delay: 140,
              child: const PeakHoursChart(),
            );

            if (!isWide) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  occupancyCard,
                  const SizedBox(height: 20),
                  peakHoursChart,
                  const SizedBox(height: 20),
                  _buildAnimatedWidget(
                    delay: 160,
                    child: PaymentFunnelChart(stats: _stats),
                  ),
                ],
              );
            }

            return Column(
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: occupancyCard),
                    const SizedBox(width: 16),
                    Expanded(child: peakHoursChart),
                  ],
                ),
                const SizedBox(height: 16),
                _buildAnimatedWidget(
                  delay: 160,
                  child: PaymentFunnelChart(stats: _stats),
                ),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _buildAnimatedWidget({required int delay, required Widget child}) {
    final animation = CurvedAnimation(
      parent: _animationController,
      curve: Interval(
        delay / 1200,
        ((delay + 400) / 1200).clamp(0.0, 1.0),
        curve: Curves.easeOutCubic,
      ),
    );

    final offsetAnimation = Tween<Offset>(
      begin: const Offset(0, 0.1),
      end: Offset.zero,
    ).animate(animation);

    return FadeTransition(
      opacity: animation,
      child: SlideTransition(
        position: offsetAnimation,
        child: child,
      ),
    );
  }

  Widget _buildLoadingState() {
    return SingleChildScrollView(
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(16.0, MediaQuery.of(context).padding.top + kToolbarHeight + 8.0, 16.0, 100.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const AppShimmer(width: 150, height: 16),
          const SizedBox(height: 8),
          const AppShimmer(width: 200, height: 32),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, constraints) {
              final isWide = constraints.maxWidth >= 700;
              return GridView.count(
                padding: EdgeInsets.zero,
                crossAxisCount: isWide ? 4 : 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisSpacing: 16,
                mainAxisSpacing: 16,
                childAspectRatio: isWide ? 2.8 : 1.3,
                children: List.generate(
                  4,
                  (index) => const AppShimmer(
                    width: double.infinity,
                    height: 120,
                    borderRadius: 24,
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 20),
          const AppShimmer(width: double.infinity, height: 300, borderRadius: 24),
        ],
      ),
    );
  }

  String _formatMetricValue(dynamic value) {
    if (value == null) return '0';
    final numValue = num.tryParse(value.toString()) ?? 0;
    return numValue.round().toString();
  }

}
