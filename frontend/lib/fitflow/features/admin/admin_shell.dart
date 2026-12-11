import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/auth/auth_provider.dart';
import '../../core/notifications/push_notification_service.dart';
import '../../core/config/client_config.dart';
import 'admin_onboarding_page.dart';
import 'fga_subscription_gate_page.dart';
import 'fitflow_platform_plan_provider.dart';
import 'widgets/desktop_sidebar.dart';
import 'fitflow_bot.dart';

class AdminShell extends ConsumerStatefulWidget {
  final StatefulNavigationShell navigationShell;

  const AdminShell({
    super.key,
    required this.navigationShell,
  });

  @override
  ConsumerState<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends ConsumerState<AdminShell> {
  bool _isLoading = true;
  bool _onboardingCompleted = false;
  bool _eventsEnabled = false;
  bool _storeEnabled = false;
  bool _sponsorsEnabled = false;
  bool _fgaBillingBlocked = false;
  Map<String, dynamic>? _fgaSubscription;

  @override
  void initState() {
    super.initState();
    _initializeData();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final authProvider = ref.read(authNotifierProvider.notifier);
      PushNotificationService.initialize(authProvider);
    });
  }

  Future<void> _initializeData() async {
    if (!mounted) return;
    final ctSettings = await _loadCTSettingsFuture();
    final fgaSub = await _loadFgaSubscription();
    if (mounted) {
      setState(() {
        _onboardingCompleted = true;
        _eventsEnabled = ctSettings['eventsEnabled'] ?? false;
        _storeEnabled = ctSettings['storeEnabled'] ?? false;
        _sponsorsEnabled = ctSettings['sponsorsEnabled'] ?? false;
        _fgaSubscription = fgaSub;
        _fgaBillingBlocked = fgaSub?['isBlocked'] == true;
        _isLoading = false;
      });
    }
  }

  Future<Map<String, dynamic>?> _loadFgaSubscription() async {
    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;
      if (token == null) return null;
      final result = await client.query('fit_billing:getSubscription', {'token': token});
      if (result is Map) return Map<String, dynamic>.from(result);
    } catch (e) {
      debugPrint('Error loading FGA subscription: $e');
    }
    return null;
  }

  Future<void> _recheckFgaSubscription() async {
    final fgaSub = await _loadFgaSubscription();
    if (!mounted) return;
    setState(() {
      _fgaSubscription = fgaSub;
      _fgaBillingBlocked = fgaSub?['isBlocked'] == true;
    });
  }

  Future<Map<String, bool>> _loadCTSettingsFuture() async {
    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token != null) {
        final result = await client.query('cts:getMyCT', {'token': token});
        if (result != null && result is Map) {
          return {
            'eventsEnabled': result['eventsEnabled'] == true,
            'storeEnabled': result['storeEnabled'] == true,
            'sponsorsEnabled': result['sponsorsEnabled'] == true,
          };
        }
      }
    } catch (e) {
      debugPrint('Error loading CT settings: $e');
    }
    return {
      'eventsEnabled': false,
      'storeEnabled': false,
      'sponsorsEnabled': false,
    };
  }

  void _showAddMenu(BuildContext context) {
    final options = [
      _ShellAddOption(
        label: 'Novo Membro (FitBot)',
        subtitle: 'Matrícula guiada via Chatbot',
        icon: Icons.smart_toy_rounded,
        color: ClientConfig.primaryColor,
        onTap: () {
          Navigator.pop(context);
          abrirFitflowBot(context, fluxo: 'cadastrar_membro');
        },
      ),
      _ShellAddOption(
        label: 'Nova Turma (FitBot)',
        subtitle: 'Criação de turma via Chatbot',
        icon: Icons.fitness_center_outlined,
        color: Colors.orange,
        onTap: () {
          Navigator.pop(context);
          abrirFitflowBot(context, fluxo: 'cadastrar_turma');
        },
      ),
      _ShellAddOption(
        label: 'Nova Modalidade',
        subtitle: 'Criar estilo ou arte marcial',
        icon: Icons.sports_martial_arts_outlined,
        color: Colors.amber,
        onTap: () {
          Navigator.pop(context);
          context.push('/admin/academia/turmas/modalidade/formulario');
        },
      ),
      _ShellAddOption(
        label: 'Novo Plano',
        subtitle: 'Configurar plano de mensalidade',
        icon: Icons.card_membership_outlined,
        color: Colors.orangeAccent,
        onTap: () {
          Navigator.pop(context);
          context.push('/admin/academia/planos/formulario', extra: null);
        },
      ),
      _ShellAddOption(
        label: 'Novo Cupom',
        subtitle: 'Criar código de desconto',
        icon: Icons.confirmation_number_outlined,
        color: Colors.amberAccent,
        onTap: () {
          Navigator.pop(context);
          context.push('/admin/academia/planos/cupons/formulario', extra: null);
        },
      ),
    ];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.7),
      builder: (context) {
        return DraggableScrollableSheet(
          initialChildSize: 0.6,
          minChildSize: 0.35,
          maxChildSize: 0.85,
          expand: false,
          builder: (context, scrollController) {
            return ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                child: Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFF09090B).withValues(alpha: 0.95),
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.08),
                    ),
                  ),
                  child: ListView.separated(
                    controller: scrollController,
                    padding: const EdgeInsets.all(20),
                    itemCount: options.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final opt = options[index];
                      return ListTile(
                        leading: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: opt.color.withValues(alpha: 0.12),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(opt.icon, color: opt.color, size: 20),
                        ),
                        title: Text(
                          opt.label,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        subtitle: Text(
                          opt.subtitle,
                          style: const TextStyle(
                            color: Colors.white54,
                            fontSize: 12,
                          ),
                        ),
                        trailing: const Icon(
                          Icons.arrow_forward_ios_rounded,
                          color: Colors.white24,
                          size: 14,
                        ),
                        onTap: opt.onTap,
                      );
                    },
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        backgroundColor: const Color(0xFF000000),
        body: Center(
          child: CircularProgressIndicator(
            valueColor: AlwaysStoppedAnimation<Color>(ClientConfig.primaryColor),
          ),
        ),
      );
    }

    if (!_onboardingCompleted) {
      return AdminOnboardingPage(
        onCompleted: () {
          setState(() {
            _onboardingCompleted = true;
          });
        },
      );
    }

    if (_fgaBillingBlocked && _fgaSubscription != null) {
      return FgaSubscriptionGatePage(
        subscription: _fgaSubscription!,
        onUnblocked: _recheckFgaSubscription,
      );
    }

    final screenWidth = MediaQuery.of(context).size.width;
    final isDesktop = screenWidth >= 900;

    if (!isDesktop) {
      return Scaffold(
        backgroundColor: const Color(0xFF000000),
        body: Stack(
          children: [
            widget.navigationShell,
            const Positioned(
              right: 16,
              bottom: 20,
              child: FitflowBotFloatingLauncher(),
            ),
          ],
        ),
      );
    }

    final user = ref.watch(authNotifierProvider).currentUser;
    final platformPlan = user?['platformPlan'] ?? 'basico';
    final isPro = platformPlan == 'pro';
    final planAsync = ref.watch(fitflowPlatformPlanProvider);
    final planInfo = planAsync.maybeWhen(
      data: (plan) => plan,
      orElse: () => FitflowPlatformPlanInfo(
        planId: platformPlan.toString(),
        label: isPro ? 'Plano Pro' : 'Plano Starter',
        isPremium: isPro,
      ),
    );

    final currentPath = GoRouterState.of(context).uri.path;

    return Scaffold(
      backgroundColor: const Color(0xFF000000),
      body: Stack(
        children: [
          Row(
            children: [
              DesktopSidebar(
                currentPath: currentPath,
                user: user,
                planInfo: planInfo,
                eventsEnabled: _eventsEnabled,
                storeEnabled: _storeEnabled,
                sponsorsEnabled: _sponsorsEnabled,
                onOpenAddMenu: () => _showAddMenu(context),
              ),
              Expanded(
                child: widget.navigationShell,
              ),
            ],
          ),
          const Positioned(
            right: 28,
            bottom: 24,
            child: FitflowBotFloatingLauncher(),
          ),
        ],
      ),
    );
  }
}

class _ShellAddOption {
  final String label;
  final String subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _ShellAddOption({
    required this.label,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.onTap,
  });
}
