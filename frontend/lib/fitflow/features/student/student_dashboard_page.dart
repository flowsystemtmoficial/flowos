import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/auth/auth_provider.dart';
import '../../core/providers/providers.dart';
import '../../core/notifications/notifications_page.dart';
import '../../core/network/error_handler.dart';
import '../../core/services/cache_service.dart';
import '../../core/widgets/animated_background.dart';
import '../../core/widgets/greeting_widget.dart';
import '../../core/widgets/app_shimmer.dart';
import 'widgets/financial_card.dart';
import 'widgets/modality_card.dart';
import 'widgets/graduation_progress.dart';
import 'widgets/weekly_goal_card.dart';
import 'widgets/announcement_carousel.dart';
import 'widgets/ranking_card.dart';
import 'package:go_router/go_router.dart';

class StudentDashboardPage extends ConsumerStatefulWidget {
  const StudentDashboardPage({super.key});

  @override
  ConsumerState<StudentDashboardPage> createState() => _StudentDashboardPageState();
}

class _StudentDashboardPageState extends ConsumerState<StudentDashboardPage> with SingleTickerProviderStateMixin {
  bool _isLoading = true;
  Map<String, dynamic>? _profile;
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
            _unreadNotificationsCount = count as int;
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
    
    // Load from cache first
    final cachedProfile = CacheService.get('student_profile');
    if (cachedProfile != null) {
      _profile = cachedProfile;
      _isLoading = false;
      unawaited(_animationController.forward());
    }
    
    _fetchProfile();
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  Future<void> _fetchProfile() async {
    if (_profile == null) {
      setState(() {
        _isLoading = true;
        _error = null;
      });
    }

    unawaited(_fetchUnreadCount());

    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final memberRepository = ref.read(memberRepositoryProvider);
      final token = await authProvider.authService.getToken();

      if (token == null) throw Exception('Sessão expirada.');

      final data = await memberRepository.getMe(token: token);

      // Save to cache
      await CacheService.set('student_profile', data);

      if (mounted) {
        setState(() {
          _profile = data;
          _isLoading = false;
        });
        if (!_animationController.isCompleted) {
          unawaited(_animationController.forward());
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = ErrorHandler.getFriendlyMessage(e);
          _isLoading = false;
        });
      }
    }
  }

  void _handleLogout() async {
    final authProvider = ref.read(authNotifierProvider.notifier);
    await authProvider.logout();
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final weekdays = ['Segunda-feira', 'Terça-feira', 'Quarta-feira', 'Quinta-feira', 'Sexta-feira', 'Sábado', 'Domingo'];
    final months = ['Janeiro', 'Fevereiro', 'Março', 'Abril', 'Maio', 'Junho', 'Julho', 'Agosto', 'Setembro', 'Outubro', 'Novembro', 'Dezembro'];
    final dateText = '${weekdays[now.weekday - 1]}, ${now.day} de ${months[now.month - 1]}';

    return Scaffold(
      backgroundColor: const Color(0xFF000000),
      appBar: AppBar(
        backgroundColor: const Color(0xFF000000),
        elevation: 0,
        centerTitle: true,
        title: const Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  GreetingWidget(),
                  Text(
                    'Painel do Aluno',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
                  ),
                ],
              ),
            ),
          ],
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
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (context) => const NotificationsPage(),
                ),
              ).then((_) {
                _fetchUnreadCount();
              });
            },
          ),
          IconButton(
            icon: const Icon(Icons.logout_outlined, color: Colors.white70),
            onPressed: () {
              showDialog(
                context: context,
                builder: (context) => AlertDialog(
                  backgroundColor: const Color(0xFF231F1C),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24),
                    side: BorderSide(color: Colors.white.withValues(alpha: 0.06)),
                  ),
                  title: const Text('Sair', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                  content: const Text('Deseja realmente sair da sua conta?', style: TextStyle(color: Colors.white70)),
                  actions: [
                    TextButton(
                      onPressed: () => context.pop(),
                      child: const Text('Cancelar', style: TextStyle(color: Colors.white54)),
                    ),
                    ElevatedButton(
                      onPressed: () {
                        context.pop();
                        _handleLogout();
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFFF6D00),
                      ),
                      child: const Text('Sair'),
                    ),
                  ],
                ),
              );
            },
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
                                  const SizedBox(height: 24),
                                  ElevatedButton.icon(
                                    onPressed: _fetchProfile,
                                    icon: const Icon(Icons.refresh),
                                    label: const Text('Tentar Novamente'),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: const Color(0xFFFF6D00),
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
                      onRefresh: _fetchProfile,
                      color: const Color(0xFFFF6D00),
                      backgroundColor: const Color(0xFF231F1C),
                      child: SingleChildScrollView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(16.0, 12.0, 16.0, 80.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Welcome Header with Date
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
                            const SizedBox(height: 4),
                            _buildAnimatedWidget(
                              delay: 50,
                              child: _buildWelcomeHeader(),
                            ),
                            const SizedBox(height: 24),
                            
                            // NEW: Announcement Wall
                            _buildAnimatedWidget(
                              delay: 80,
                              child: const AnnouncementCarousel(),
                            ),
                            const SizedBox(height: 24),

                            // NEW: Weekly Training Goal
                            _buildAnimatedWidget(
                              delay: 100,
                              child: const WeeklyGoalCard(classesAttendedThisWeek: 2), // Mock value
                            ),
                            const SizedBox(height: 16),
                            
                            // Financial Status Card
                            _buildAnimatedWidget(
                              delay: 120,
                              child: FinancialCard(
                                member: _profile?['member'] ?? {},
                                onRefresh: _fetchProfile,
                              ),
                            ),
                            const SizedBox(height: 12),
                            
                            // Class Info Card
                            _buildAnimatedWidget(
                              delay: 200,
                              child: ModalityCard(
                                member: _profile?['member'] ?? {},
                              ),
                            ),
                            const SizedBox(height: 16),

                            // NEW: Attendance Ranking
                            _buildAnimatedWidget(
                              delay: 210,
                              child: const RankingCard(),
                            ),
                            const SizedBox(height: 12),

                            // Graduation Progress
                            _buildAnimatedWidget(
                              delay: 220,
                              child: const GraduationProgress(),
                            ),
                          ],
                        ),
                      ),
                    ),
      ),
    );
  }

  Widget _buildAnimatedWidget({required int delay, required Widget child}) {
    final animation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _animationController,
        curve: Interval(
          delay / 1000,
          (delay + 400) / 1000,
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
            offset: Offset(0, 30 * (1 - animation.value)),
            child: widget,
          ),
        );
      },
      child: child,
    );
  }

  Widget _buildLoadingState() {
    return const SingleChildScrollView(
      physics: NeverScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(16.0, 12.0, 16.0, 80.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppShimmer(width: 120, height: 14),
          SizedBox(height: 12),
          Row(
            children: [
              AppShimmer(width: 64, height: 64, borderRadius: 32),
              SizedBox(width: 18),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AppShimmer(width: 150, height: 24),
                  SizedBox(height: 4),
                  AppShimmer(width: 120, height: 14),
                ],
              )
            ],
          ),
          SizedBox(height: 24),
          AppShimmer(width: double.infinity, height: 180, borderRadius: 24),
          SizedBox(height: 24),
          AppShimmer(width: double.infinity, height: 120, borderRadius: 24),
          SizedBox(height: 16),
          AppShimmer(width: double.infinity, height: 140, borderRadius: 24),
        ],
      ),
    );
  }

  Widget _buildWelcomeHeader() {
    final member = _profile?['member'] ?? {};
    final name = member['name'] ?? 'Aluno';

    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const LinearGradient(
              colors: [Color(0xFFFF6D00), Color(0xFFFFC107)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFFFF6D00).withValues(alpha: 0.3),
                blurRadius: 16,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: CircleAvatar(
            radius: 32,
            backgroundColor: const Color(0xFF1A1A1A),
            backgroundImage: member['avatarUrl'] != null && member['avatarUrl'].toString().isNotEmpty
                ? NetworkImage(member['avatarUrl'].toString())
                : null,
            child: (member['avatarUrl'] == null || member['avatarUrl'].toString().isEmpty)
                ? Text(
                    name.isNotEmpty ? name.substring(0, 1).toUpperCase() : 'A',
                    style: const TextStyle(
                      color: Color(0xFFFF6D00),
                      fontSize: 28,
                      fontWeight: FontWeight.w900,
                    ),
                  )
                : null,
          ),
        ),
        const SizedBox(width: 18),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              RichText(
                text: TextSpan(
                  children: [
                    const TextSpan(
                      text: 'Olá, ',
                      style: TextStyle(
                        fontSize: 24,
                        color: Colors.white70,
                        fontWeight: FontWeight.w300,
                      ),
                    ),
                    TextSpan(
                      text: '${name.split(' ')[0]}! 👊',
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                        letterSpacing: -0.5,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 4),
              const GreetingWidget(
                prefix: 'Pronto para treinar esta',
                style: TextStyle(
                  fontSize: 14,
                  color: Colors.white60,
                  letterSpacing: 0.3,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
