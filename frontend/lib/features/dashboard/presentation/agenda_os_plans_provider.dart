import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/auth/auth_service.dart';
import '../../../core/auth/auth_provider.dart';
import '../../../core/network/convex_client.dart';

enum AgendaOsPlan {
  appointmentsOnly, // Plano Básico (apenas agendamentos)
  allAccess,        // Plano Premium (acesso completo)
}

// ─── Provider do plano ativo (lido do userContext) ────────────────────────────

class AgendaOsPlanNotifier extends StateNotifier<AgendaOsPlan> {
  final Ref _ref;

  AgendaOsPlanNotifier(this._ref) : super(AgendaOsPlan.allAccess) {
    _loadPlan();
  }

  static const _kPlanKey = 'agenda_os_active_plan';

  static String getPlanKey(String email) =>
      'agenda_os_active_plan_${email.toLowerCase().trim()}';

  Future<void> _loadPlan() async {
    try {
      final currentUser = _ref.read(currentUserProvider);
      final prefs = await SharedPreferences.getInstance();

      if (currentUser != null) {
        final userContext = _ref.read(userContextProvider).value;
        if (userContext != null &&
            userContext['user'] != null &&
            userContext['user']['agendaOsPlan'] != null) {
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

  /// Atualiza o plano localmente (chamado após confirmação de pagamento)
  Future<void> setPlan(AgendaOsPlan plan) async {
    state = plan;
    try {
      final currentUser = _ref.read(currentUserProvider);
      final prefs = await SharedPreferences.getInstance();

      if (currentUser != null) {
        final emailKey = getPlanKey(currentUser.email);
        await prefs.setString(emailKey, plan.toString());
      }
      await prefs.setString(_kPlanKey, plan.toString());

      // Invalida userContext para forçar reload com novo plano do servidor
      _ref.invalidate(userContextProvider);
    } catch (_) {}
  }

  /// Atualiza o state diretamente (chamado via microtask do provider externo)
  void forceState(AgendaOsPlan plan) {
    state = plan;
  }
}

final agendaOsPlanProvider =
    StateNotifierProvider<AgendaOsPlanNotifier, AgendaOsPlan>((ref) {
  ref.watch(currentUserProvider);
  final userContextAsync = ref.watch(userContextProvider);
  final notifier = AgendaOsPlanNotifier(ref);

  if (userContextAsync.valueOrNull != null) {
    final planStr =
        userContextAsync.value!['user']?['agendaOsPlan'] as String?;
    if (planStr != null) {
      final plan = AgendaOsPlan.values.firstWhere(
        (e) => e.toString() == planStr,
        orElse: () => AgendaOsPlan.allAccess,
      );
      // Usa microtask para não modificar state durante o build
      Future.microtask(() {
        if (notifier.mounted) notifier.forceState(plan);
      });
    }
  }
  return notifier;
});

final agendaOsPlanExpiredProvider = Provider<bool>((ref) {
  final userContextAsync = ref.watch(userContextProvider);
  if (userContextAsync.valueOrNull != null) {
    final expired =
        userContextAsync.value!['user']?['agendaOsPlanExpired'] as bool?;
    return expired ?? false;
  }
  return false;
});

// ─── Providers de billing BarberFlow (PIX real via Mercado Pago) ─────────────

/// Retorna o status de assinatura real do usuário no servidor
final barberSubscriptionProvider =
    FutureProvider.autoDispose<Map<String, dynamic>?>((ref) async {
  final convex = ref.watch(convexClientProvider);
  try {
    final raw = await convex.query('barber_billing:getSubscription', {});
    return raw != null ? Map<String, dynamic>.from(raw) : null;
  } catch (e) {
    return null;
  }
});

/// Retorna a lista de faturas do usuário BarberFlow
final barberInvoicesProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  final convex = ref.watch(convexClientProvider);
  try {
    final raw = await convex.query('barber_billing:getInvoices', {});
    if (raw == null || raw is! List) return [];
    return raw.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  } catch (e) {
    return [];
  }
});

// ─── Provider de preços (mantém configurabilidade futura) ────────────────────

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
      state = {'basic': basicPrice, 'premium': premiumPrice};
    } catch (_) {}
  }

  Future<void> updatePrices(double basic, double premium) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble(kBasicPriceKey, basic);
      await prefs.setDouble(kPremiumPriceKey, premium);
      state = {'basic': basic, 'premium': premium};
    } catch (_) {}
  }
}

final agendaOsPricingProvider =
    StateNotifierProvider<AgendaOsPricingNotifier, Map<String, double>>((ref) {
  return AgendaOsPricingNotifier();
});
