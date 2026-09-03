import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/auth/auth_provider.dart';
import '../../core/auth/admin_access.dart';
import '../../core/config/client_config.dart';
import '../../core/widgets/animated_background.dart';
import 'package:go_router/go_router.dart';
import '../../core/providers/providers.dart';
import 'events_sales_page.dart';
import 'sponsors_sales_page.dart';
import 'store_sales_page.dart';

class AcademyPage extends ConsumerStatefulWidget {
  const AcademyPage({super.key});

  @override
  ConsumerState<AcademyPage> createState() => _AcademyPageState();
}

class _AcademyPageState extends ConsumerState<AcademyPage> {
  bool _isLoading = true;
  String? _error;

  // Data
  List<dynamic> _members = [];
  List<dynamic> _classes = [];
  List<String> _modalities = [];
  bool _eventsEnabled = false;
  bool _siteEnabled = false;
  bool _tutorialsEnabled = false;
  bool _storeEnabled = false;
  bool _sponsorsEnabled = false;
  bool _vzapsEnabled = false;
  Map<String, dynamic>? _ct;
  List<dynamic> _tutorials = [];
  List<dynamic> _testimonials = [];
  int _whatsappTodayCount = 0;
  int _unreadNotificationsCount = 0;

  @override
  void initState() {
    super.initState();
    _loadAllData();
    _fetchUnreadCount();
  }

  Future<void> _fetchUnreadCount() async {
    if (!mounted) return;
    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      if (token != null) {
        final count = await authProvider.authService.client.query('notifications:getUnreadCount', {'token': token});
        if (mounted) {
          setState(() {
            _unreadNotificationsCount = (count as num).toInt();
          });
        }
      }
    } catch (e) {
      debugPrint('Erro ao buscar notificações: $e');
    }
  }

  Future<void> _loadAllData() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) {
        throw Exception('Token não encontrado.');
      }

      final Map<String, dynamic> membersQueryArgs = {
        'token': token,
        'paginationOpts': {
          'numItems': 150,
          'cursor': null,
        },
      };

      // Fetch everything concurrently to optimize performance
      final results = await Future.wait([
        client.query('cts:getMyCT', {'token': token}),
        client.query('categories:listByToken', {'token': token}),
        client.query('members:listByCTPaginated', membersQueryArgs),
        client.query('tutorials:listAdmin', {'token': token}),
        client.query('testimonials:listByCT', {'token': token}),
        client.query('cts:getVzapsConfig', {'token': token}),
        client.query('notifications:listBillingReminderLogs',
            {'token': token, 'limit': 100}),
      ]);

      final ctData = results[0];
      final classesResult = results[1] ?? [];
      final membersResult = results[2];
      final tutorialsResult = results[3] ?? [];
      final testimonialsResult = results[4] ?? [];
      final vzapsCfg = results[5] as Map<String, dynamic>?;
      final logs = (results[6] as List<dynamic>?) ?? [];

      // Conta envios de hoje
      final now = DateTime.now();
      final todayCount = logs.where((l) {
        final ts = (l['createdAt'] as num?)?.toInt() ?? 0;
        final dt = DateTime.fromMillisecondsSinceEpoch(ts);
        return dt.year == now.year &&
            dt.month == now.month &&
            dt.day == now.day &&
            l['whatsappSent'] == true;
      }).length;

      if (mounted) {
        setState(() {
          _ct = ctData as Map<String, dynamic>?;
          _classes = classesResult;
          _members = membersResult?['page'] ?? [];
          _modalities = List<String>.from(ctData?['modalities'] ?? []);
          _eventsEnabled = ctData?['eventsEnabled'] == true;
          _siteEnabled = ctData?['siteEnabled'] == true;
          _tutorialsEnabled = ctData?['tutorialsEnabled'] == true;
          _storeEnabled = ctData?['storeEnabled'] == true;
          _sponsorsEnabled = ctData?['sponsorsEnabled'] == true;
          _vzapsEnabled = vzapsCfg?['vzapsEnabled'] == true;
          _tutorials = tutorialsResult as List<dynamic>? ?? [];
          _testimonials = testimonialsResult as List<dynamic>? ?? [];
          _whatsappTodayCount = todayCount;
          _isLoading = false;
        });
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

  Future<void> _showEventsUpgradeDialog() async {
    final updated = await EventsSalesPage.show(context);
    if (updated == true) {
      _loadAllData();
    }
  }

  Future<void> _showSponsorsUpgradeDialog() async {
    final updated = await SponsorsSalesPage.show(context);
    if (updated == true) {
      _loadAllData();
    }
  }

  Future<void> _showStoreUpgradeDialog() async {
    final updated = await StoreSalesPage.show(context);
    if (updated == true) {
      _loadAllData();
    }
  }

  void _navigateToMembers() {
    final user = ref.read(authNotifierProvider).currentUser;
    context.go(membersListRouteForUser(user));
  }

  void _navigateToClasses({int initialTab = 0}) {
    context.go('/admin/academia/turmas?tab=$initialTab');
  }

  void _navigateToEvents() {
    context.go('/admin/academia/eventos');
  }

  void _navigateToTutorials() {
    context.go('/admin/academia/tutoriais');
  }

  void _navigateToSite() {
    context.go('/admin/academia/site');
  }

  void _navigateToPlans() {
    context.go('/admin/academia/planos');
  }

  void _navigateToSponsors() {
    context.go('/admin/academia/patrocinadores');
  }

  void _navigateToStore() {
    context.go('/admin/academia/loja');
  }

  void _navigateToResultsAndTestimonials({int initialTab = 0}) {
    context.go('/admin/academia/resultados?tab=$initialTab');
  }

  void _navigateToWhatsappAutomation() {
    context.go('/admin/academia/automacao-whatsapp');
  }

  @override
  Widget build(BuildContext context) {
    final modalityIndex = ref.watch(modalityIndexProvider);
    final user = ref.watch(authNotifierProvider).currentUser;
    bool canModule(String id) => canAccessAdminModule(user, id);
    final filteredMembersCount = _members.where((m) {
      if (modalityIndex == 0) return true;
      final id = m['_id']?.toString() ?? '';
      final hash = id.hashCode.abs() % 100;
      final isMartialArtsOnly = hash < 40;
      final isBoth = hash >= 40 && hash < 70;
      final isBodybuildingOnly = hash >= 70;
      
      if (modalityIndex == 1) return isMartialArtsOnly || isBoth;
      if (modalityIndex == 2) return isBodybuildingOnly;
      return true;
    }).length;

    int pendingTestimonials = 0;
    int approvedTestimonials = 0;
    int galleryPhotos = 0;

    String? heroTitle;
    String? heroImage;

    if (_ct != null) {
      final landingPage = _ct!['landingPage'] as Map<String, dynamic>?;
      if (landingPage != null) {
        final hero = landingPage['hero'] as Map<String, dynamic>?;
        if (hero != null) {
          heroTitle = hero['title'];
          heroImage = hero['backgroundImage'] ?? hero['backgroundImageId'];
        }

        final gallery = landingPage['gallery'];
        if (gallery is Map<String, dynamic>) {
          final items = gallery['items'] as List<dynamic>?;
          galleryPhotos = items?.length ?? 0;
        } else if (gallery is List<dynamic>) {
          galleryPhotos = gallery.length;
        }
      }

      pendingTestimonials = _testimonials.where((t) => t['status'] == 'pending').length;
      approvedTestimonials = _testimonials.where((t) => t['status'] == 'approved').length;
    }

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
        title: Text(
          (user?['ctName'] != null && user!['ctName'].toString().trim().isNotEmpty)
              ? user['ctName'].toString()
              : 'Unidade',
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w800,
            fontSize: 20,
            letterSpacing: -0.5,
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
                final user = ref.read(authNotifierProvider).currentUser;
                context.push(
                  isInstructorUser(user)
                      ? '/admin/perfil/configuracoes'
                      : '/admin/perfil/configuracoes/geral',
                );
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
                  tag: 'admin-avatar-academy',
                  child: Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF00F0FF).withValues(alpha: 0.3),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: CircleAvatar(
                      radius: 18,
                      backgroundColor: const Color(0xFF00F0FF).withValues(alpha: 0.15),
                      child: user?['ctLogoUrl'] != null && user!['ctLogoUrl'].toString().isNotEmpty
                          ? ClipOval(
                              child: Image.network(
                                user['ctLogoUrl'].toString(),
                                width: double.infinity,
                                height: double.infinity,
                                fit: BoxFit.cover,
                                errorBuilder: (context, error, stackTrace) {
                                  final displayUnitName = user['ctName'] ?? 'U';
                                  return Text(
                                    displayUnitName.toString().isNotEmpty ? displayUnitName.toString().substring(0, 1).toUpperCase() : 'U',
                                    style: const TextStyle(color: Color(0xFF00F0FF), fontWeight: FontWeight.bold, fontSize: 16),
                                  );
                                },
                              ),
                            )
                          : Builder(
                              builder: (context) {
                                final displayUnitName = user?['ctName'] ?? 'U';
                                return Text(
                                  displayUnitName.toString().isNotEmpty ? displayUnitName.toString().substring(0, 1).toUpperCase() : 'U',
                                  style: const TextStyle(color: Color(0xFF00F0FF), fontWeight: FontWeight.bold, fontSize: 16),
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
              ? const Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SizedBox(
                        width: 48,
                        height: 48,
                        child: CircularProgressIndicator(
                          valueColor: AlwaysStoppedAnimation<Color>(Color(0xFFFF6D00)),
                          strokeWidth: 3,
                        ),
                      ),
                      SizedBox(height: 16),
                      Text(
                        'Carregando portal da unidade...',
                        style: TextStyle(color: Colors.white54, fontSize: 14),
                      ),
                    ],
                  ),
                )
              : _error != null
                  ? Center(
                      child: Container(
                        padding: const EdgeInsets.all(24),
                        margin: const EdgeInsets.all(32),
                        decoration: BoxDecoration(
                          color: const Color(0xFF161616),
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(color: Colors.redAccent.withValues(alpha: 0.2)),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.error_outline, color: Colors.redAccent, size: 48),
                            const SizedBox(height: 16),
                            Text(
                              _error!,
                              style: const TextStyle(color: Colors.white70, fontSize: 14),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 20),
                            ElevatedButton(
                              onPressed: _loadAllData,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFFFF6D00),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                              child: const Text('Tentar Novamente', style: TextStyle(color: Colors.white)),
                            ),
                          ],
                        ),
                      ),
                    )
                  : SafeArea(
                      child: RefreshIndicator(
                        onRefresh: _loadAllData,
                        color: const Color(0xFFFF6D00),
                        backgroundColor: const Color(0xFF161616),
                        child: SingleChildScrollView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const Text(
                                'GERENCIAMENTO',
                                style: TextStyle(
                                  color: Colors.white54,
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 0.8,
                                ),
                              ),
                              const SizedBox(height: 16),
                                GridView.count(
                                  shrinkWrap: true,
                                  physics: const NeverScrollableScrollPhysics(),
                                  crossAxisCount: MediaQuery.of(context).size.width >= 1100 ? 5 : (MediaQuery.of(context).size.width >= 800 ? 4 : (MediaQuery.of(context).size.width >= 550 ? 3 : 2)),
                                  mainAxisSpacing: 16,
                                  crossAxisSpacing: 16,
                                  childAspectRatio: 0.9,
                                  children: [
                                  if (canModule('members'))
                                  _buildLinkCard(
                                    title: 'Membros',
                                    subtitle: 'Gerencie perfis, matrículas e pagamentos',
                                    icon: Icons.people_outline,
                                    color: const Color(0xFF00F0FF),
                                    badgeText: '${filteredMembersCount} ativos',
                                    imagePath: 'assets/capas/membros e alunos.png',
                                    onTap: _navigateToMembers,
                                  ),
                                  if (canModule('classes'))
                                  _buildLinkCard(
                                    title: 'Turmas e Horários',
                                    subtitle: 'Gerencie turmas, horários e modalidades',
                                    icon: Icons.fitness_center_outlined,
                                    color: const Color(0xFF00F0FF),
                                    badgeText: '${_classes.length} turmas • ${_modalities.length} mods',
                                    imagePath: 'assets/capas/Turmas e Horários.png',
                                    onTap: () => _navigateToClasses(initialTab: 0),
                                  ),
                                  if (canModule('finance'))
                                  _buildLinkCard(
                                    title: 'Planos',
                                    subtitle: 'Gerencie planos e mensalidades da unidade',
                                    icon: Icons.card_membership_outlined,
                                    color: const Color(0xFF00F0FF),
                                    imagePath: 'assets/capas/Planos.png',
                                    onTap: _navigateToPlans,
                                  ),
                                  if (canModule('sponsors'))
                                    _buildLinkCard(
                                      title: 'Patrocinadores',
                                      subtitle: _sponsorsEnabled
                                          ? 'Gerencie patrocinadores do site/TV'
                                          : 'Monetize com logos no site, telão e cards de luta',
                                      icon: _sponsorsEnabled
                                          ? Icons.handshake_outlined
                                          : Icons.lock_outline,
                                      color: _sponsorsEnabled
                                          ? const Color(0xFF00F0FF)
                                          : ClientConfig.primaryColor,
                                      badgeText: _sponsorsEnabled ? 'Ativo' : 'Premium ⚡',
                                      badgeColor: _sponsorsEnabled
                                          ? Colors.greenAccent
                                          : ClientConfig.primaryColor,
                                      imagePath: 'assets/patrocinios.png',
                                      onTap: _sponsorsEnabled
                                          ? _navigateToSponsors
                                          : _showSponsorsUpgradeDialog,
                                    ),
                                  if (canModule('store'))
                                    _buildLinkCard(
                                      title: 'Loja',
                                      subtitle: _storeEnabled
                                          ? 'Gerencie produtos, estoque e vendas'
                                          : 'Venda produtos no app dos alunos com PIX',
                                      icon: _storeEnabled
                                          ? Icons.shopping_bag_outlined
                                          : Icons.lock_outline,
                                      color: _storeEnabled
                                          ? const Color(0xFF00F0FF)
                                          : const Color(0xFF10B981),
                                      badgeText: _storeEnabled ? 'Ativo' : 'Premium ⚡',
                                      badgeColor: _storeEnabled
                                          ? Colors.greenAccent
                                          : const Color(0xFF10B981),
                                      imagePath: 'assets/capas/Loja.png',
                                      onTap: _storeEnabled
                                          ? _navigateToStore
                                          : _showStoreUpgradeDialog,
                                    ),
                                  if (canModule('whatsapp'))
                                  _buildLinkCard(
                                    title: 'Automação WhatsApp',
                                    subtitle: _vzapsEnabled
                                        ? (_whatsappTodayCount > 0
                                            ? '$_whatsappTodayCount mensagens enviadas hoje'
                                            : 'Ativa — envia às 8h automaticamente')
                                        : 'Configure para enviar cobranças automáticas',
                                    icon: Icons.smart_toy_outlined,
                                    color: const Color(0xFF25D366),
                                    badgeText: _vzapsEnabled
                                        ? (_whatsappTodayCount > 0
                                            ? '$_whatsappTodayCount hoje'
                                            : 'Ativo')
                                        : null,
                                    badgeColor: const Color(0xFF25D366),
                                    imagePath: 'assets/capas/automacao.png',
                                    onTap: _navigateToWhatsappAutomation,
                                  ),
                                  if (canModule('events'))
                                  _buildLinkCard(
                                    title: 'Eventos & Graduações',
                                    subtitle: _eventsEnabled
                                        ? 'Gerencie seminários, torneios e graduações'
                                        : 'Campeonatos, exames de faixas e venda de inscrições',
                                    icon: _eventsEnabled
                                        ? Icons.emoji_events_outlined
                                        : Icons.lock_outline,
                                    color: _eventsEnabled
                                        ? const Color(0xFF00F0FF)
                                        : const Color(0xFF9333EA),
                                    badgeText: _eventsEnabled ? 'Ativo' : 'Premium ⚡',
                                    badgeColor: _eventsEnabled
                                        ? Colors.greenAccent
                                        : const Color(0xFF9333EA),
                                    imagePath: 'assets/capas/eventos.png',
                                    onTap: _eventsEnabled
                                        ? _navigateToEvents
                                        : _showEventsUpgradeDialog,
                                  ),
                                  if (_tutorialsEnabled && canModule('tutorials'))
                                    _buildLinkCard(
                                      title: 'Tutoriais',
                                      subtitle: 'Gerencie vídeos e guias para os alunos',
                                      icon: Icons.play_circle_outline,
                                      color: const Color(0xFF00F0FF),
                                      imagePath: 'assets/capas/tutoriais.png',
                                      badgeText: _tutorials.isNotEmpty ? '${_tutorials.length} total' : null,
                                      onTap: _navigateToTutorials,
                                    ),
                                  if (_siteEnabled && canModule('site')) ...[
                                    _buildLinkCard(
                                      title: 'Site Público',
                                      subtitle: heroTitle ?? 'Sem título definido',
                                      icon: Icons.language_outlined,
                                      color: const Color(0xFF00F0FF),
                                      badgeText: heroImage != null ? 'Online' : 'Incompleto',
                                      badgeColor: heroImage != null ? Colors.greenAccent : Colors.amberAccent,
                                      imagePath: 'assets/capas/sitepublico.png',
                                      onTap: _navigateToSite,
                                    ),
                                    _buildLinkCard(
                                      title: 'Resultados e Depoimentos',
                                      subtitle: '$galleryPhotos fotos/conquistas • $approvedTestimonials depoimentos',
                                      icon: Icons.emoji_events_outlined,
                                      color: const Color(0xFF00F0FF),
                                      badgeText: pendingTestimonials > 0 ? '$pendingTestimonials novo(s)' : null,
                                      badgeColor: Colors.redAccent,
                                      imagePath: 'assets/capas/resultadosedepimentos.png',
                                      onTap: () => _navigateToResultsAndTestimonials(initialTab: 0),
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 100),
                            ],
                          ),
                        ),
                      ),
                    ),
      ),
    );
  }



  Widget _buildLinkCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    String? badgeText,
    Color? badgeColor,
    String? imagePath,
    required VoidCallback onTap,
  }) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12.0, sigmaY: 12.0),
        child: Container(
          decoration: BoxDecoration(
            color: const Color(0xFF09090B),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: const Color(0xFF1F2937),
              width: 1.0,
            ),
            image: imagePath != null
                ? DecorationImage(
                    image: AssetImage(imagePath),
                    fit: BoxFit.cover,
                    opacity: 0.15, // Efeito ultra-minimalista no fundo
                  )
                : null,
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(24),
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: color.withValues(alpha: 0.1),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(icon, color: color, size: 28),
                        ),
                        if (badgeText != null)
                          Flexible(
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: (badgeColor ?? color).withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: (badgeColor ?? color).withValues(alpha: 0.2),
                                  width: 1,
                                ),
                              ),
                              child: Text(
                                badgeText,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: badgeColor ?? color,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          )
                        else
                          Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.white.withValues(alpha: 0.03),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.05),
                                width: 1,
                              ),
                            ),
                            child: const Icon(
                              Icons.chevron_right_rounded,
                              color: Colors.white54,
                              size: 20,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Expanded(
                      child: Text(
                        subtitle,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white54,
                          fontSize: 12,
                          height: 1.3,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
