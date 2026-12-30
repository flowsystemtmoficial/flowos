import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/widgets/animated_background.dart';
import '../../../core/widgets/flow_command_center_header.dart';
import '../../../core/widgets/touch_scale_effect.dart';
import '../../../core/widgets/status_pulse_led.dart';
import '../../../core/notifications/notifications_provider.dart';
import '../../core/auth/auth_provider.dart';
import '../../core/config/client_config.dart';
import 'widgets/student_command_center_carousel.dart';
import 'dart:async';
import '../../core/services/cache_service.dart';
import '../../core/network/error_handler.dart';
import '../../core/providers/providers.dart';
import 'widgets/financial_card.dart';
import 'package:flow_os/core/screens/screen_access.dart';

class StudentCommandCenterScreen extends ConsumerStatefulWidget {
  const StudentCommandCenterScreen({super.key});

  @override
  ConsumerState<StudentCommandCenterScreen> createState() => _StudentCommandCenterScreenState();
}

class _StudentCommandCenterScreenState extends ConsumerState<StudentCommandCenterScreen> {
  bool _isLoading = true;
  bool _imagesLoaded = false;
  Map<String, dynamic>? _profile;
  String? _error;

  @override
  void initState() {
    super.initState();
    
    // Load from cache first
    final cachedProfile = CacheService.get('student_profile');
    if (cachedProfile != null) {
      _profile = cachedProfile;
      _isLoading = false;
    }
    
    _fetchProfile();
  }

  Future<void> _fetchProfile() async {
    if (_profile == null) {
      setState(() {
        _isLoading = true;
        _error = null;
      });
    }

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

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_imagesLoaded) {
      _preloadAssets();
    }
  }

  Future<void> _preloadAssets() async {
    try {
      await Future.wait([
        precacheImage(const AssetImage('assets/capas/fitflow_students.png'), context),
        precacheImage(const AssetImage('assets/capas/fitflow_classes.png'), context),
        precacheImage(const AssetImage('assets/capas/Turmas e Horários.png'), context),
        precacheImage(const AssetImage('assets/capas/eventos.png'), context),
        precacheImage(const AssetImage('assets/capas/Loja.png'), context),
        precacheImage(const AssetImage('assets/capas/fitflow_perfil.jpeg'), context),
        precacheImage(const AssetImage('assets/capas/faturas.png'), context),
      ]);
    } catch (e) {
      // Ignora falha de precache caso algum asset não carregue temporariamente
    }
    if (mounted) {
      setState(() {
        _imagesLoaded = true;
      });
    }
  }

  void _handleLogout() async {
    final authProvider = ref.read(authNotifierProvider.notifier);
    await authProvider.logout();
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null && _profile == null) {
      return Scaffold(
        backgroundColor: const Color(0xFF000000),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: const Color(0xFF16161C),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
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
                          backgroundColor: ClientConfig.primaryColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (_isLoading || !_imagesLoaded) {
      return Scaffold(
        backgroundColor: const Color(0xFF000000),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(
                width: 180,
                child: ClipRRect(
                  borderRadius: const BorderRadius.all(Radius.circular(10)),
                  child: LinearProgressIndicator(
                    minHeight: 5,
                    backgroundColor: const Color(0xFF16161C),
                    valueColor: AlwaysStoppedAnimation<Color>(ClientConfig.primaryColor),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'INICIALIZANDO CENTRAL DE COMANDO...',
                style: TextStyle(
                  color: Colors.white60,
                  fontSize: 11,
                  letterSpacing: 0.5,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final mediaQuery = MediaQuery.of(context);
    final screenWidth = mediaQuery.size.width;

    double padding = 20.0;
    if (screenWidth >= 900) {
      padding = 40.0;
    } else if (screenWidth >= 600) {
      padding = 30.0;
    }

    final bool isWeb = screenWidth >= 900;
    final int crossAxisCount = isWeb ? 2 : 1;
    final double cardHeight = isWeb ? 210.0 : 150.0;

    final double gridWidth = screenWidth - (padding * 2);
    final double totalSpacing = (crossAxisCount - 1) * 16.0;
    final double cellWidth = (gridWidth - totalSpacing) / crossAxisCount;
    final double childAspectRatio = cellWidth / cardHeight;

    final member = _profile?['member'];
    final ct = member?['ct'];
    final platformPlan = ct?['platformPlan']?.toString() ?? 'premium';
    final storeEnabled = ct?['storeEnabled'] == true;

    // Lista de Módulos Principais do Aluno
    final modules = [
      _ModuleItem(
        title: 'Turmas e Horários',
        subtitle: 'Consulte a grade semanal e os horários das aulas do CT',
        eyebrow: 'GRADE DE AULAS',
        route: '/aluno/painel/turmas',
        glowColor: ClientConfig.primaryColor,
        coverPath: 'assets/capas/fitflow_classes.png',
      ),
      _ModuleItem(
        title: 'Minha graduação',
        subtitle: 'Sua faixa e graus registrados pela academia',
        eyebrow: 'TATAME',
        route: '/aluno/painel/jornada-graduacao',
        glowColor: ClientConfig.primaryColor,
        coverPath: 'assets/capas/eventos.png',
      ),
      if (platformPlan != 'basico') ...[
        _ModuleItem(
          title: 'Treinar & Frequência',
          subtitle: 'Check-in por QR Code, presença e histórico de aulas',
          eyebrow: 'MARCAR PRESENÇA',
          route: '/aluno/treinar',
          glowColor: ClientConfig.primaryColor,
          coverPath: 'assets/capas/Turmas e Horários.png',
        ),
        _ModuleItem(
          title: 'Eventos & Seminários',
          subtitle: 'Calendário de graduações, competições e workshops',
          eyebrow: 'COMPROMISSOS',
          route: '/aluno/eventos',
          glowColor: ClientConfig.primaryColor,
          coverPath: 'assets/capas/eventos.png',
        ),
      ],
      if (storeEnabled)
        _ModuleItem(
          title: 'Loja Oficial',
          subtitle: 'Roupas, acessórios, suplementos e produtos oficiais',
          eyebrow: 'EQUIPAMENTOS',
          route: '/aluno/loja',
          glowColor: ClientConfig.primaryColor,
          coverPath: 'assets/capas/Loja.png',
        ),
      _ModuleItem(
        title: 'Meus Planos',
        subtitle: 'Trocar plano, PIX, liberação e histórico de faturas',
        eyebrow: 'FINANCEIRO',
        route: '/aluno/perfil/planos',
        glowColor: ClientConfig.primaryColor,
        coverPath: 'assets/capas/faturas.png',
      ),
    ].where((m) => ref.watch(screenGateProvider)(m.route)).toList();

    // Obtém o estado das notificações para o badge no customActions do Header
    final notifications = ref.watch(notificationsProvider);
    final hasUnread = notifications.any((n) => n.status == 'unread');

    final customActions = [
      TouchScaleEffect(
        onTap: () => context.push('/aluno/painel/notificacoes'),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: const BoxDecoration(shape: BoxShape.circle),
              child: const Icon(
                Icons.notifications_none_rounded,
                color: Colors.white,
                size: 20,
              ),
            ),
            if (hasUnread)
              const Positioned(
                right: 6,
                top: 6,
                child: StatusPulseLed(color: Colors.redAccent, size: 6),
              ),
          ],
        ),
      ),
      const SizedBox(width: 2),
      TouchScaleEffect(
        onTap: () => context.push('/aluno/perfil'),
        child: Container(
          padding: const EdgeInsets.all(8),
          decoration: const BoxDecoration(shape: BoxShape.circle),
          child: const Icon(
            Icons.settings_outlined,
            color: Colors.white,
            size: 20,
          ),
        ),
      ),
      const SizedBox(width: 2),
      TouchScaleEffect(
        onTap: () {
          showDialog(
            context: context,
            builder: (context) => AlertDialog(
              backgroundColor: const Color(0xFF16161C),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
                side: BorderSide(color: Colors.white.withValues(alpha: 0.06)),
              ),
              title: const Text('Sair', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
              content: const Text('Deseja realmente sair da sua conta?', style: TextStyle(color: Colors.white70)),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancelar', style: TextStyle(color: Colors.white54)),
                ),
                ElevatedButton(
                  onPressed: () {
                    Navigator.pop(context);
                    _handleLogout();
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: ClientConfig.primaryColor,
                  ),
                  child: const Text('Sair'),
                ),
              ],
            ),
          );
        },
        child: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.redAccent.withValues(alpha: 0.1),
            shape: BoxShape.circle,
          ),
          child: const Icon(
            Icons.logout_rounded,
            color: Colors.redAccent,
            size: 20,
          ),
        ),
      ),
    ];

    return Scaffold(
      backgroundColor: const Color(0xFF070709),
      body: AnimatedBackground(
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            // Header
            SliverToBoxAdapter(
              child: FlowCommandCenterHeader(
                title: ClientConfig.appName,
                glowColor: ClientConfig.primaryColor,
                customActions: customActions,
              ),
            ),

            // Carrossel Estratégico do Aluno (Meta da Semana e Avisos do CT)
            if (platformPlan != 'basico')
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.only(top: 16.0),
                  child: StudentCommandCenterCarousel(padding: padding),
                ),
              ),

            // Situação Financeira (Mensalidade Pendente/Atrasada)
            if (_profile != null && _profile!['member'] != null)
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(padding, 20.0, padding, 0.0),
                  child: FinancialCard(
                    member: _profile!['member'] ?? {},
                    onRefresh: _fetchProfile,
                  ),
                ),
              ),

            // Grid de Módulos (Central de Comando do Aluno)
            SliverPadding(
              padding: EdgeInsets.only(
                left: padding,
                right: padding,
                top: 28.0,
                bottom: 100.0, // Espaço extra para a BottomNavigationBar flutuante
              ),
              sliver: SliverGrid(
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: crossAxisCount,
                  crossAxisSpacing: 16.0,
                  mainAxisSpacing: 16.0,
                  childAspectRatio: childAspectRatio,
                ),
                delegate: SliverChildBuilderDelegate(
                  (context, index) {
                    final mod = modules[index];
                    return TouchScaleEffect(
                      onTap: () {
                        if (mod.route.startsWith('/aluno/painel/') ||
                            mod.route == '/aluno/perfil/planos' ||
                            mod.route == '/aluno/perfil/faturas') {
                          context.push(mod.route);
                        } else {
                          context.go(mod.route);
                        }
                      },
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(24),
                        child: BackdropFilter(
                          filter: ImageFilter.blur(sigmaX: 12.0, sigmaY: 12.0),
                          child: Container(
                            decoration: BoxDecoration(
                              color: const Color(0xFF16161C).withValues(alpha: 0.85),
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.06),
                                width: 1.0,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.2),
                                  blurRadius: 15,
                                  offset: const Offset(0, 6),
                                ),
                              ],
                            ),
                            child: Stack(
                              children: [
                                // Imagem de capa à direita com fade
                                Positioned.fill(
                                  child: Align(
                                    alignment: Alignment.centerRight,
                                    child: FractionallySizedBox(
                                      widthFactor: 0.7,
                                      child: ShaderMask(
                                        shaderCallback: (rect) {
                                          return LinearGradient(
                                            begin: Alignment.centerRight,
                                            end: Alignment.centerLeft,
                                            colors: [
                                              Colors.black.withValues(alpha: 0.55),
                                              Colors.transparent,
                                            ],
                                          ).createShader(rect);
                                        },
                                        blendMode: BlendMode.dstIn,
                                        child: Image.asset(
                                          mod.coverPath,
                                          fit: BoxFit.cover,
                                          errorBuilder: (context, error, stackTrace) {
                                            return const SizedBox.shrink();
                                          },
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                // InkWell interativo
                                Positioned.fill(
                                  child: Material(
                                    color: Colors.transparent,
                                    child: InkWell(
                                      onTap: () {
                                        if (mod.route.startsWith('/aluno/painel/') ||
                                            mod.route == '/aluno/perfil/planos' ||
                                            mod.route == '/aluno/perfil/faturas') {
                                          context.push(mod.route);
                                        } else {
                                          context.go(mod.route);
                                        }
                                      },
                                      borderRadius: BorderRadius.circular(24),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(horizontal: 22.0, vertical: 20.0),
                                        child: Row(
                                          children: [
                                            // Conteúdo de Textos
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                mainAxisAlignment: MainAxisAlignment.center,
                                                children: [
                                                  // Eyebrow neon superior
                                                  Text(
                                                    mod.eyebrow,
                                                    style: GoogleFonts.inter(
                                                      color: mod.glowColor,
                                                      fontSize: 9.5,
                                                      fontWeight: FontWeight.w800,
                                                      letterSpacing: 1.5,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 8),
                                                  // Título Principal
                                                  Text(
                                                    mod.title,
                                                    maxLines: 1,
                                                    overflow: TextOverflow.ellipsis,
                                                    style: GoogleFonts.outfit(
                                                      color: Colors.white,
                                                      fontSize: isWeb ? 22 : 20,
                                                      fontWeight: FontWeight.bold,
                                                      letterSpacing: -0.2,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 6),
                                                  // Descrição do Módulo
                                                  Text(
                                                    mod.subtitle,
                                                    maxLines: 2,
                                                    overflow: TextOverflow.ellipsis,
                                                    style: GoogleFonts.inter(
                                                      color: Colors.white.withValues(alpha: 0.6),
                                                      fontSize: 12,
                                                      fontWeight: FontWeight.w400,
                                                      height: 1.3,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            const SizedBox(width: 16),
                                            // Chevron à direita iluminado na cor do glow
                                            Container(
                                              padding: const EdgeInsets.all(8),
                                              decoration: BoxDecoration(
                                                shape: BoxShape.circle,
                                                color: mod.glowColor.withValues(alpha: 0.1),
                                                border: Border.all(
                                                  color: mod.glowColor.withValues(alpha: 0.15),
                                                  width: 1,
                                                ),
                                              ),
                                              child: Icon(
                                                Icons.chevron_right_rounded,
                                                color: mod.glowColor,
                                                size: 20,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                  childCount: modules.length,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ModuleItem {
  final String title;
  final String subtitle;
  final String eyebrow;
  final String route;
  final Color glowColor;
  final String coverPath;

  const _ModuleItem({
    required this.title,
    required this.subtitle,
    required this.eyebrow,
    required this.route,
    required this.glowColor,
    required this.coverPath,
  });
}
