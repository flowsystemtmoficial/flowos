import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/auth/auth_service.dart';
import '../../../core/auth/auth_provider.dart';
import '../../../core/network/convex_client.dart';

enum AgendaOsPlan {
  appointmentsOnly, // Plano Agendamentos (apenas tela de Agendamentos)
  allAccess,        // Plano Completo (acesso a todas as telas)
}

class AgendaOsPlanNotifier extends StateNotifier<AgendaOsPlan> {
  final Ref _ref;

  AgendaOsPlanNotifier(this._ref) : super(AgendaOsPlan.allAccess) {
    _loadPlan();
  }

  static const _kPlanKey = 'agenda_os_active_plan';

  static String getPlanKey(String email) => 'agenda_os_active_plan_${email.toLowerCase().trim()}';

  Future<void> _loadPlan() async {
    try {
      final currentUser = _ref.read(currentUserProvider);
      final prefs = await SharedPreferences.getInstance();
      
      if (currentUser != null) {
        final userContext = _ref.read(userContextProvider).value;
        if (userContext != null && userContext['user'] != null && userContext['user']['agendaOsPlan'] != null) {
          final planStr = userContext['user']['agendaOsPlan'] as String;
          state = AgendaOsPlan.values.firstWhere(
            (e) => e.toString() == planStr,
            orElse: () => AgendaOsPlan.allAccess,
          );
          return;
        }

        final emailKey = getPlanKey(currentUser.email);
        final planStr = prefs.getString(emailKey);
        if (planStr != null) {
          state = AgendaOsPlan.values.firstWhere(
            (e) => e.toString() == planStr,
            orElse: () => AgendaOsPlan.allAccess,
          );
          return;
        }
      }
      
      // Fallback para chave antiga
      final planStr = prefs.getString(_kPlanKey);
      if (planStr != null) {
        state = AgendaOsPlan.values.firstWhere(
          (e) => e.toString() == planStr,
          orElse: () => AgendaOsPlan.allAccess,
        );
      }
    } catch (_) {}
  }

  Future<void> setPlan(AgendaOsPlan plan) async {
    state = plan;
    try {
      final currentUser = _ref.read(currentUserProvider);
      final prefs = await SharedPreferences.getInstance();
      
      if (currentUser != null) {
        final emailKey = getPlanKey(currentUser.email);
        await prefs.setString(emailKey, plan.toString());
        
        final convex = _ref.read(convexClientProvider);
        await convex.mutation('api:updateUserPlan', {
          'email': currentUser.email,
          'plan': plan.toString(),
        });
        
        _ref.invalidate(userContextProvider);
      }
      
      await prefs.setString(_kPlanKey, plan.toString());
    } catch (_) {}
  }
}

final agendaOsPlanProvider = StateNotifierProvider<AgendaOsPlanNotifier, AgendaOsPlan>((ref) {
  ref.watch(currentUserProvider);
  final userContextAsync = ref.watch(userContextProvider);
  final notifier = AgendaOsPlanNotifier(ref);
  
  if (userContextAsync.valueOrNull != null) {
    final planStr = userContextAsync.value!['user']?['agendaOsPlan'] as String?;
    if (planStr != null) {
      final plan = AgendaOsPlan.values.firstWhere(
        (e) => e.toString() == planStr,
        orElse: () => AgendaOsPlan.allAccess,
      );
      Future.microtask(() {
        if (notifier.mounted) {
          notifier.state = plan;
        }
      });
    }
  }
  return notifier;
});

class AgendaOsPricingNotifier extends StateNotifier<Map<String, double>> {
  AgendaOsPricingNotifier() : super({'basic': 39.90, 'premium': 79.90}) {
    _loadPrices();
  }

  static const kBasicPriceKey = 'agenda_os_price_basic';
  static const kPremiumPriceKey = 'agenda_os_price_premium';

  Future<void> _loadPrices() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final basicPrice = prefs.getDouble(kBasicPriceKey) ?? 39.90;
      final premiumPrice = prefs.getDouble(kPremiumPriceKey) ?? 79.90;
      state = {
        'basic': basicPrice,
        'premium': premiumPrice,
      };
    } catch (_) {}
  }

  Future<void> updatePrices(double basic, double premium) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble(kBasicPriceKey, basic);
      await prefs.setDouble(kPremiumPriceKey, premium);
      state = {
        'basic': basic,
        'premium': premium,
      };
    } catch (_) {}
  }
}

final agendaOsPricingProvider = StateNotifierProvider<AgendaOsPricingNotifier, Map<String, double>>((ref) {
  return AgendaOsPricingNotifier();
});
