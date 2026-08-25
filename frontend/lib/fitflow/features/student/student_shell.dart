import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/auth/auth_provider.dart';
import '../../core/notifications/push_notification_service.dart';
import 'student_onboarding_page.dart';
import '../../core/config/client_config.dart';

class StudentShell extends ConsumerStatefulWidget {
  final StatefulNavigationShell navigationShell;

  const StudentShell({
    super.key,
    required this.navigationShell,
  });

  @override
  ConsumerState<StudentShell> createState() => _StudentShellState();
}

class _StudentShellState extends ConsumerState<StudentShell> {
  bool _isLoadingOnboarding = true;
  bool _onboardingCompleted = false;

  @override
  void initState() {
    super.initState();
    _checkOnboardingStatus();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final authProvider = ref.read(authNotifierProvider.notifier);
      PushNotificationService.initialize(authProvider);
    });
  }

  @override
  void dispose() {
    super.dispose();
  }

  Future<void> _checkOnboardingStatus() async {
    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      debugPrint('StudentShell: _checkOnboardingStatus. isViewingAsStudent=${authProvider.isViewingAsStudent}');

      // Se estiver visualizando como aluno sendo admin, pula onboarding
      if (authProvider.isViewingAsStudent) {
        if (mounted) {
          setState(() {
            _onboardingCompleted = true;
            _isLoadingOnboarding = false;
          });
        }
        return;
      }

      if (authProvider.currentUser != null) {
        final serverCompleted =
            authProvider.currentUser?['onboardingCompleted'] == true;
        
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool('fightflow_onboarding_completed', serverCompleted);
        
        if (serverCompleted) {
          if (mounted) {
            setState(() {
              _onboardingCompleted = true;
              _isLoadingOnboarding = false;
            });
          }
          return;
        }
      }

      // Check if user is already pre-configured (has birthDate, plan, and category/class)
      final currentUser = authProvider.currentUser;
      final memberBirthDate =
          currentUser?['memberBirthDate'] as String? ??
          currentUser?['birthDate'] as String?;
      final memberPlanId = currentUser?['memberPlanId'] as String?;
      final memberCategoryId = currentUser?['memberCategoryId'] as String?;

      if (memberBirthDate != null &&
          memberBirthDate.isNotEmpty &&
          memberPlanId != null &&
          memberPlanId.isNotEmpty &&
          memberCategoryId != null &&
          memberCategoryId.isNotEmpty) {
        final success = await authProvider.completeStudentOnboardingBypass();
        if (success) {
          if (mounted) {
            setState(() {
              _onboardingCompleted = true;
              _isLoadingOnboarding = false;
            });
          }
          final prefs = await SharedPreferences.getInstance();
          await prefs.setBool('fightflow_onboarding_completed', true);
          return;
        }
      }

      final prefs = await SharedPreferences.getInstance();
      final completed =
          prefs.getBool('fightflow_onboarding_completed') ?? false;
      if (mounted) {
        setState(() {
          _onboardingCompleted = completed;
          _isLoadingOnboarding = false;
        });
      }
    } catch (e) {
      debugPrint('Error loading onboarding status: $e');
      if (mounted) {
        setState(() {
          _onboardingCompleted = true; // Fallback to avoid blocking user
          _isLoadingOnboarding = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = ref.watch(authNotifierProvider);
    final isActualAdmin =
        authProvider.currentUser?['role'] == 'admin' ||
        authProvider.currentUser?['role'] == 'instructor';
    final isViewingAsStudent = authProvider.isViewingAsStudent;

    debugPrint('StudentShell: building. isViewingAsStudent=$isViewingAsStudent, isLoadingOnboarding=$_isLoadingOnboarding');

    if (_isLoadingOnboarding) {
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
      return StudentOnboardingPage(
        onCompleted: () {
          setState(() {
            _onboardingCompleted = true;
          });
        },
      );
    }

    final isWebLayout = MediaQuery.of(context).size.width >= 800;

    final adminBanner = (isActualAdmin && isViewingAsStudent)
        ? Container(
            color: ClientConfig.primaryColor,
            width: double.infinity,
            padding: EdgeInsets.only(
              top: MediaQuery.of(context).padding.top + 6,
              bottom: 6,
              left: 16,
              right: 16,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Row(
                  children: [
                    Icon(
                      Icons.visibility_outlined,
                      color: Colors.white,
                      size: 18,
                    ),
                    SizedBox(width: 8),
                    Text(
                      'Visualizando como Aluno',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
                TextButton(
                  onPressed: () {
                    ref.read(authNotifierProvider.notifier).setViewingAsStudent(false);
                  },
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 4,
                    ),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    backgroundColor: Colors.white.withValues(alpha: 0.2),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text(
                    'Sair da visão',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 11,
                    ),
                  ),
                ),
              ],
            ),
          )
        : null;

    if (isWebLayout) {
      return Scaffold(
        backgroundColor: const Color(0xFF000000),
        body: Column(
          children: [
            ?adminBanner,
            Expanded(
              child: Row(
                children: [
                  _buildWebRail(),
                  Expanded(
                    child: widget.navigationShell,
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFF000000),
      extendBody: true,
      body: Column(
        children: [
          ?adminBanner,
          Expanded(child: widget.navigationShell),
        ],
      ),
      bottomNavigationBar: Theme(
        data: Theme.of(context).copyWith(canvasColor: Colors.transparent),
        child: SafeArea(
          child: Container(
            height: 72,
            margin: const EdgeInsets.fromLTRB(18, 0, 18, 12),
            decoration: BoxDecoration(
              color: const Color(0xFF09090B).withValues(alpha: 0.85),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: const Color(0xFF1F2937),
                width: 1.0,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.35),
                  blurRadius: 20,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _buildNavItem(
                      0,
                      Icons.dashboard_outlined,
                      Icons.dashboard,
                      'Painel',
                    ),
                    _buildNavItem(
                      1,
                      Icons.qr_code_scanner_outlined,
                      Icons.qr_code_scanner,
                      'Treinar',
                    ),
                    _buildNavItem(
                      2,
                      Icons.emoji_events_outlined,
                      Icons.emoji_events,
                      'Eventos',
                    ),
                    _buildNavItem(
                      3,
                      Icons.shopping_bag_outlined,
                      Icons.shopping_bag,
                      'Loja',
                    ),
                    _buildNavItem(
                      4,
                      Icons.person_outline,
                      Icons.person,
                      'Perfil',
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

  /// Sidebar de navegação para web/desktop.
  Widget _buildWebRail() {
    const navItems = [
      (
        icon: Icons.dashboard_outlined,
        activeIcon: Icons.dashboard,
        label: 'Painel',
      ),
      (
        icon: Icons.qr_code_scanner_outlined,
        activeIcon: Icons.qr_code_scanner,
        label: 'Treinar',
      ),
      (
        icon: Icons.emoji_events_outlined,
        activeIcon: Icons.emoji_events,
        label: 'Eventos',
      ),
      (
        icon: Icons.shopping_bag_outlined,
        activeIcon: Icons.shopping_bag,
        label: 'Loja',
      ),
      (icon: Icons.person_outline, activeIcon: Icons.person, label: 'Perfil'),
    ];

    return Container(
      width: 220,
      decoration: const BoxDecoration(
        color: Color(0xFF09090B),
        border: Border(
          right: BorderSide(
            color: Color(0xFF1F2937),
            width: 1,
          ),
        ),
      ),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Logo / marca
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
              child: Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: ClientConfig.primaryColor,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: ClientConfig.logoUrl.isNotEmpty
                        ? Image.network(ClientConfig.logoUrl, fit: BoxFit.contain)
                        : Image.asset('assets/images/logo-atualizada.png', fit: BoxFit.contain),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    ClientConfig.appName.toUpperCase(),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.5,
                    ),
                  ),
                ],
              ),
            ),
            // Itens de navegação
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                itemCount: navItems.length,
                separatorBuilder: (_, _) => const SizedBox(height: 4),
                itemBuilder: (context, index) {
                  final item = navItems[index];
                  final isSelected = widget.navigationShell.currentIndex == index;
                  return GestureDetector(
                    onTap: () {
                      widget.navigationShell.goBranch(
                        index,
                        initialLocation: index == widget.navigationShell.currentIndex,
                      );
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      curve: Curves.easeOutCubic,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? ClientConfig.primaryColor.withValues(alpha: 0.12)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            isSelected ? item.activeIcon : item.icon,
                            color: isSelected
                                ? ClientConfig.primaryColor
                                : Colors.white38,
                            size: 22,
                          ),
                          const SizedBox(width: 14),
                          Text(
                            item.label,
                            style: TextStyle(
                              color: isSelected
                                  ? ClientConfig.primaryColor
                                  : Colors.white54,
                              fontWeight: isSelected
                                  ? FontWeight.bold
                                  : FontWeight.w500,
                              fontSize: 14,
                            ),
                          ),
                          if (isSelected) ...[
                            const Spacer(),
                            Container(
                              width: 4,
                              height: 4,
                              decoration: BoxDecoration(
                                color: ClientConfig.primaryColor,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNavItem(
    int index,
    IconData icon,
    IconData activeIcon,
    String label,
  ) {
    final isSelected = widget.navigationShell.currentIndex == index;
    return GestureDetector(
      onTap: () {
        widget.navigationShell.goBranch(
          index,
          initialLocation: index == widget.navigationShell.currentIndex,
        );
      },
      behavior: HitTestBehavior.opaque,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOutCubic,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: isSelected
                  ? ClientConfig.primaryColor.withValues(alpha: 0.12)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(
              isSelected ? activeIcon : icon,
              color: isSelected ? ClientConfig.primaryColor : Colors.white38,
              size: 24,
            ),
          ),
          const SizedBox(height: 2),
          AnimatedDefaultTextStyle(
            duration: const Duration(milliseconds: 200),
            style: TextStyle(
              fontSize: 10,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
              color: isSelected ? ClientConfig.primaryColor : Colors.white38,
              letterSpacing: 0.2,
            ),
            child: Text(label),
          ),
        ],
      ),
    );
  }
}
