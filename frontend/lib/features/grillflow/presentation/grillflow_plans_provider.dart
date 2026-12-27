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
  '/grillflow/caixa',
  '/grillflow/balcao',
  '/grillflow/delivery',
  '/grillflow/cardapio',
  '/grillflow/equipe',
  '/grillflow/financeiro',
  '/grillflow/retaguarda',
  '/grillflow/plans',
];

const kGrillDefaultBasicPrice = 70.0;
const kGrillDefaultPremiumPrice = 99.90;

class GrillOsPlanNotifier extends StateNotifier<GrillOsPlan> {
  final Ref _ref;

  GrillOsPlanNotifier(this._ref) : super(GrillOsPlan.pdvOnly) {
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
        final emailKey = getPlanKey(currentUser.email);
        await prefs.setString(emailKey, GrillOsPlan.pdvOnly.toString());
      }
      await prefs.setString(_kPlanKey, GrillOsPlan.pdvOnly.toString());
      state = GrillOsPlan.pdvOnly;
    } catch (_) {
      state = GrillOsPlan.pdvOnly;
    }
  }

  Future<void> setPlan(GrillOsPlan plan) async {
    state = GrillOsPlan.pdvOnly;
    try {
      final currentUser = _ref.read(currentUserProvider);
      final prefs = await SharedPreferences.getInstance();

      if (currentUser != null) {
        final emailKey = getPlanKey(currentUser.email);
        await prefs.setString(emailKey, GrillOsPlan.pdvOnly.toString());
      }
      await prefs.setString(_kPlanKey, GrillOsPlan.pdvOnly.toString());
      _ref.invalidate(userContextProvider);
    } catch (_) {}
  }

  void forceState(GrillOsPlan plan) {
    state = GrillOsPlan.pdvOnly;
  }
}

final grillOsPlanProvider =
    StateNotifierProvider<GrillOsPlanNotifier, GrillOsPlan>((ref) {
  ref.watch(currentUserProvider);
  final userContextAsync = ref.watch(userContextProvider);
  final notifier = GrillOsPlanNotifier(ref);

  if (userContextAsync.valueOrNull != null) {
    Future.microtask(() {
      if (notifier.mounted) notifier.forceState(GrillOsPlan.pdvOnly);
    });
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
  GrillOsPricingNotifier(this._convex)
      : super({'basic': kGrillDefaultBasicPrice, 'premium': kGrillDefaultPremiumPrice}) {
    _loadPrices();
  }

  final ConvexClient _convex;

  static const kBasicPriceKey = 'grill_os_price_basic';
  static const kPremiumPriceKey = 'grill_os_price_premium';

  Future<void> _loadPrices() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final basicPrice = prefs.getDouble(kBasicPriceKey) ?? kGrillDefaultBasicPrice;
      final premiumPrice = prefs.getDouble(kPremiumPriceKey) ?? kGrillDefaultPremiumPrice;
      state = {'basic': basicPrice, 'premium': premiumPrice};

      // Preço publicado no painel; o último fica salvo para uso sem rede.
      final remote = await _convex.query('grill_billing:getPrices', {});
      final basic = (remote?['basic'] as num?)?.toDouble();
      final premium = (remote?['premium'] as num?)?.toDouble();
      if (!mounted || basic == null || premium == null) return;
      state = {'basic': basic, 'premium': premium};
      await prefs.setDouble(kBasicPriceKey, basic);
      await prefs.setDouble(kPremiumPriceKey, premium);
    } catch (_) {}
  }
}

final grillOsPricingProvider =
    StateNotifierProvider<GrillOsPricingNotifier, Map<String, double>>((ref) {
  return GrillOsPricingNotifier(ref.watch(convexClientProvider));
});
