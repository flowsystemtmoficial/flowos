import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/auth/auth_provider.dart';
import '../../../core/auth/auth_service.dart';
import '../../../core/network/convex_client.dart';

enum GrillOsPlan {
  pdvOnly,
  allAccess,
}

/// Rotas liberadas no Plano Básico do GrillFlow.
const kGrillBasicPlanRoutes = [
  '/grillflow/mesas',
  '/grillflow/comandas',
  '/grillflow/balcao',
  '/grillflow/delivery',
  '/grillflow/cardapio',
  '/grillflow/equipe',
  '/grillflow/caixa',
  '/grillflow/financeiro',
  '/grillflow/relatorios',
  '/grillflow/retaguarda',
  '/grillflow/plans',
];

const kGrillDefaultBasicPrice = 70.0;
const kGrillDefaultPremiumPrice = 99.90;

class GrillOsPlanNotifier extends StateNotifier<GrillOsPlan> {
  final Ref _ref;

  GrillOsPlanNotifier(this._ref) : super(GrillOsPlan.allAccess) {
    _loadPlan();
  }

  static const _kPlanKey = 'grill_os_active_plan';

  static String getPlanKey(String email) =>
      'grill_os_active_plan_${email.toLowerCase().trim()}';

  Future<void> _loadPlan() async {
    try {
      final currentUser = _ref.read(currentUserProvider);
      final prefs = await SharedPreferences.getInstance();

      if (currentUser != null) {
        final userContext = _ref.read(userContextProvider).value;
        if (userContext != null &&
            userContext['user'] != null &&
            userContext['user']['grillOsPlan'] != null) {
          final planStr = userContext['user']['grillOsPlan'] as String;
          state = GrillOsPlan.values.firstWhere(
            (e) => e.toString() == planStr,
            orElse: () => GrillOsPlan.allAccess,
          );
          return;
        }

        final emailKey = getPlanKey(currentUser.email);
        final planStr = prefs.getString(emailKey);
        if (planStr != null) {
          state = GrillOsPlan.values.firstWhere(
            (e) => e.toString() == planStr,
            orElse: () => GrillOsPlan.allAccess,
          );
          return;
        }
      }

      final planStr = prefs.getString(_kPlanKey);
      if (planStr != null) {
        state = GrillOsPlan.values.firstWhere(
          (e) => e.toString() == planStr,
          orElse: () => GrillOsPlan.allAccess,
        );
      }
    } catch (_) {}
  }

  Future<void> setPlan(GrillOsPlan plan) async {
    state = plan;
    try {
      final currentUser = _ref.read(currentUserProvider);
      final prefs = await SharedPreferences.getInstance();

      if (currentUser != null) {
        final emailKey = getPlanKey(currentUser.email);
        await prefs.setString(emailKey, plan.toString());
      }
      await prefs.setString(_kPlanKey, plan.toString());
      _ref.invalidate(userContextProvider);
    } catch (_) {}
  }

  void forceState(GrillOsPlan plan) {
    state = plan;
  }
}

final grillOsPlanProvider =
    StateNotifierProvider<GrillOsPlanNotifier, GrillOsPlan>((ref) {
  ref.watch(currentUserProvider);
  final userContextAsync = ref.watch(userContextProvider);
  final notifier = GrillOsPlanNotifier(ref);

  if (userContextAsync.valueOrNull != null) {
    final planStr = userContextAsync.value!['user']?['grillOsPlan'] as String?;
    if (planStr != null) {
      final plan = GrillOsPlan.values.firstWhere(
        (e) => e.toString() == planStr,
        orElse: () => GrillOsPlan.allAccess,
      );
      Future.microtask(() {
        if (notifier.mounted) notifier.forceState(plan);
      });
    }
  }
  return notifier;
});

final grillOsPlanExpiredProvider = Provider<bool>((ref) {
  final userContextAsync = ref.watch(userContextProvider);
  if (userContextAsync.valueOrNull != null) {
    final expired =
        userContextAsync.value!['user']?['grillOsPlanExpired'] as bool?;
    return expired ?? false;
  }
  return false;
});

final grillSubscriptionProvider =
    FutureProvider.autoDispose<Map<String, dynamic>?>((ref) async {
  final convex = ref.watch(convexClientProvider);
  try {
    final raw = await convex.query('grill_billing:getSubscription', {});
    return raw != null ? Map<String, dynamic>.from(raw) : null;
  } catch (e) {
    return null;
  }
});

final grillInvoicesProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  final convex = ref.watch(convexClientProvider);
  try {
    final raw = await convex.query('grill_billing:getInvoices', {});
    if (raw == null || raw is! List) return [];
    return raw.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  } catch (e) {
    return [];
  }
});

class GrillOsPricingNotifier extends StateNotifier<Map<String, double>> {
  GrillOsPricingNotifier()
      : super({'basic': kGrillDefaultBasicPrice, 'premium': kGrillDefaultPremiumPrice}) {
    _loadPrices();
  }

  static const kBasicPriceKey = 'grill_os_price_basic';
  static const kPremiumPriceKey = 'grill_os_price_premium';

  Future<void> _loadPrices() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final basicPrice = prefs.getDouble(kBasicPriceKey) ?? kGrillDefaultBasicPrice;
      final premiumPrice = prefs.getDouble(kPremiumPriceKey) ?? kGrillDefaultPremiumPrice;
      state = {'basic': basicPrice, 'premium': premiumPrice};
    } catch (_) {}
  }
}

final grillOsPricingProvider =
    StateNotifierProvider<GrillOsPricingNotifier, Map<String, double>>((ref) {
  return GrillOsPricingNotifier();
});
