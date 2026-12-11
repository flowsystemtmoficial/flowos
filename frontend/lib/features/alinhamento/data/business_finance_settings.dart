import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/convex_client.dart';

class BusinessFinanceSettings {
  final double proLabore;
  final String taxRegime;
  final double taxRate;
  final double taxFixedMonthly;
  final int reserveMonthsTarget;
  final double reserveMonthlyContribution;
  final double currentReserveBalance;
  final double customTicket;

  const BusinessFinanceSettings({
    this.proLabore = 6000.0,
    this.taxRegime = 'simples_nacional',
    this.taxRate = 6.0,
    this.taxFixedMonthly = 0.0,
    this.reserveMonthsTarget = 6,
    this.reserveMonthlyContribution = 1500.0,
    this.currentReserveBalance = 0.0,
    this.customTicket = 3000.0,
  });

  factory BusinessFinanceSettings.fromJson(Map<String, dynamic> j) {
    return BusinessFinanceSettings(
      proLabore: (j['pro_labore'] as num?)?.toDouble() ?? 6000.0,
      taxRegime: (j['tax_regime'] ?? 'simples_nacional').toString(),
      taxRate: (j['tax_rate'] as num?)?.toDouble() ?? 6.0,
      taxFixedMonthly: (j['tax_fixed_monthly'] as num?)?.toDouble() ?? 0.0,
      reserveMonthsTarget: (j['reserve_months_target'] as num?)?.toInt() ?? 6,
      reserveMonthlyContribution:
          (j['reserve_monthly_contribution'] as num?)?.toDouble() ?? 1500.0,
      currentReserveBalance:
          (j['current_reserve_balance'] as num?)?.toDouble() ?? 0.0,
      customTicket: (j['custom_ticket'] as num?)?.toDouble() ?? 3000.0,
    );
  }

  Map<String, dynamic> toJson() => {
        'pro_labore': proLabore,
        'tax_regime': taxRegime,
        'tax_rate': taxRate,
        'tax_fixed_monthly': taxFixedMonthly,
        'reserve_months_target': reserveMonthsTarget,
        'reserve_monthly_contribution': reserveMonthlyContribution,
        'current_reserve_balance': currentReserveBalance,
        'custom_ticket': customTicket,
      };

  BusinessFinanceSettings copyWith({
    double? proLabore,
    String? taxRegime,
    double? taxRate,
    double? taxFixedMonthly,
    int? reserveMonthsTarget,
    double? reserveMonthlyContribution,
    double? currentReserveBalance,
    double? customTicket,
  }) {
    return BusinessFinanceSettings(
      proLabore: proLabore ?? this.proLabore,
      taxRegime: taxRegime ?? this.taxRegime,
      taxRate: taxRate ?? this.taxRate,
      taxFixedMonthly: taxFixedMonthly ?? this.taxFixedMonthly,
      reserveMonthsTarget: reserveMonthsTarget ?? this.reserveMonthsTarget,
      reserveMonthlyContribution:
          reserveMonthlyContribution ?? this.reserveMonthlyContribution,
      currentReserveBalance:
          currentReserveBalance ?? this.currentReserveBalance,
      customTicket: customTicket ?? this.customTicket,
    );
  }
}

final businessFinanceSettingsProvider =
    FutureProvider.autoDispose<BusinessFinanceSettings>((ref) async {
  final client = ref.watch(convexClientProvider);
  try {
    final res = await client.query('alinhamento:getFinanceSettings', {});
    if (res is Map) {
      return BusinessFinanceSettings.fromJson(Map<String, dynamic>.from(res));
    }
  } catch (_) {}
  return const BusinessFinanceSettings();
});
