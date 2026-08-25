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

    return Scaffold(
      backgroundColor: const Color(0xFF000000),
      body: Column(
        children: [
          ?adminBanner,
          Expanded(child: widget.navigationShell),
        ],
      ),
    );
  }
}
