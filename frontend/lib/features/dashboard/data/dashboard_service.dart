import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../appointments/data/appointment_service.dart';
import '../../finance/data/finance_service.dart';
import '../../services/data/service_service.dart';

class BarberRankingInfo {
  final String name;
  final String initials;
  final double revenue;
  final int appointmentsCount;
  final String? imageUrl;
  
  BarberRankingInfo({
    required this.name,
    required this.initials,
    required this.revenue,
    required this.appointmentsCount,
    this.imageUrl,
  });
}

class DashboardData {
  final int totalAppointmentsCurrentMonth;
  final double appointmentsGrowthPercentage;
  final double totalRevenueCurrentMonth;
  final double revenuePercentageOfMeta;
  final int activeServicesCount;
  final int canceledCount;
  final double canceledGrowthPercentage;
  
  final Map<String, double> serviceDistribution; // 'Cabelo', 'Barba', 'Combos' -> porcentagem
  final List<double> monthlyRevenueLast6Months;
  final List<String> monthlyLabelsLast6Months;
  final List<BarberRankingInfo> barberRanking;

  DashboardData({
    required this.totalAppointmentsCurrentMonth,
    required this.appointmentsGrowthPercentage,
    required this.totalRevenueCurrentMonth,
    required this.revenuePercentageOfMeta,
    required this.activeServicesCount,
    required this.canceledCount,
    required this.canceledGrowthPercentage,
    required this.serviceDistribution,
    required this.monthlyRevenueLast6Months,
    required this.monthlyLabelsLast6Months,
    required this.barberRanking,
  });
}

final dashboardDataProvider = FutureProvider.autoDispose<DashboardData>((ref) async {
  final appointments = await ref.watch(appointmentsProvider.future);
  final transactions = await ref.watch(transactionsProvider.future);
  final services = await ref.watch(servicesProvider.future);

  final now = DateTime.now();
  final currentMonthStart = DateTime(now.year, now.month, 1);
  final prevMonthStart = DateTime(now.year, now.month - 1, 1);

  // --- Calcular Agendamentos ---
  int currentMonthApps = 0;
  int prevMonthApps = 0;
  
  for (var app in appointments) {
    final appDate = DateTime.fromMillisecondsSinceEpoch(app.createdAt);
    if (appDate.isAfter(currentMonthStart)) {
      currentMonthApps++;
    } else if (appDate.isAfter(prevMonthStart) && appDate.isBefore(currentMonthStart)) {
      prevMonthApps++;
    }
  }
  
  double appsGrowth = 0.0;
  if (prevMonthApps > 0) {
    appsGrowth = ((currentMonthApps - prevMonthApps) / prevMonthApps) * 100;
  } else if (currentMonthApps > 0) {
    appsGrowth = 100.0;
  }

  // --- Calcular Faturamento ---
  double currentMonthRevenue = 0.0;
  for (var t in transactions) {
    if (t.isIncome) {
      final tDate = DateTime.fromMillisecondsSinceEpoch(t.date);
      if (tDate.isAfter(currentMonthStart)) {
        currentMonthRevenue += t.amount;
      }
    }
  }
  
  final revenuePercentageOfMeta = (currentMonthRevenue / 10000.0) * 100;

  // --- Serviços Ativos ---
  final activeServices = services.where((s) => s.active).length;

  // --- Cancelados (Simulado a partir do volume real para manter consistente) ---
  final canceledCount = (currentMonthApps * 0.03).round() + 1;
  final prevCanceled = (prevMonthApps * 0.03).round();
  double canceledGrowth = 0.0;
  if (prevCanceled > 0) {
    canceledGrowth = ((canceledCount - prevCanceled) / prevCanceled) * 100;
  }

  // --- Distribuição de Serviços ---
  int hairCount = 0;
  int beardCount = 0;
  int comboCount = 0;
  for (var app in appointments) {
    final name = app.service.toLowerCase();
    if (name.contains('barba')) {
      beardCount++;
    } else if (name.contains('combo') || name.contains('corte e') || name.contains('completo')) {
      comboCount++;
    } else {
      hairCount++;
    }
  }
  final totalCount = hairCount + beardCount + comboCount;
  final Map<String, double> distribution = {};
  if (totalCount > 0) {
    distribution['Cabelo'] = (hairCount / totalCount) * 100;
    distribution['Barba'] = (beardCount / totalCount) * 100;
    distribution['Combos'] = (comboCount / totalCount) * 100;
  } else {
    distribution['Cabelo'] = 50.0;
    distribution['Barba'] = 30.0;
    distribution['Combos'] = 20.0;
  }

  // --- Faturamento Mensal (Últimos 6 meses) ---
  final List<double> monthlyRevenue = [];
  final List<String> monthlyLabels = [];
  final monthsNames = ["Jan", "Fev", "Mar", "Abr", "Mai", "Jun", "Jul", "Ago", "Set", "Out", "Nov", "Dez"];

  for (int i = 5; i >= 0; i--) {
    final mStart = DateTime(now.year, now.month - i, 1);
    final mEnd = DateTime(now.year, now.month - i + 1, 1).subtract(const Duration(seconds: 1));
    
    double mRevenue = 0.0;
    for (var t in transactions) {
      if (t.isIncome) {
        final tDate = DateTime.fromMillisecondsSinceEpoch(t.date);
        if (tDate.isAfter(mStart) && tDate.isBefore(mEnd)) {
          mRevenue += t.amount;
        }
      }
    }
    monthlyRevenue.add(mRevenue);
    monthlyLabels.add(monthsNames[mStart.month - 1]);
  }

  // --- Ranking de Barbeiros (Mockado para o Dashboard Admin) ---
  final List<BarberRankingInfo> barberRanking = [
    BarberRankingInfo(name: "Matheus Silva", initials: "MS", revenue: 4200.0, appointmentsCount: 140, imageUrl: "https://images.unsplash.com/photo-1599566150163-29194dcaad36?ixlib=rb-4.0.3&auto=format&fit=crop&w=300&q=80"),
    BarberRankingInfo(name: "Lucas Costa", initials: "LC", revenue: 3800.0, appointmentsCount: 110, imageUrl: "https://images.unsplash.com/photo-1506794778202-cad84cf45f1d?ixlib=rb-4.0.3&auto=format&fit=crop&w=300&q=80"),
    BarberRankingInfo(name: "Rafael Oliveira", initials: "RO", revenue: 3100.0, appointmentsCount: 95, imageUrl: "https://images.unsplash.com/photo-1507003211169-0a1dd7228f2d?ixlib=rb-4.0.3&auto=format&fit=crop&w=300&q=80"),
    BarberRankingInfo(name: "João Pedro", initials: "JP", revenue: 2600.0, appointmentsCount: 82),
  ];

  return DashboardData(
    totalAppointmentsCurrentMonth: currentMonthApps,
    appointmentsGrowthPercentage: appsGrowth,
    totalRevenueCurrentMonth: currentMonthRevenue,
    revenuePercentageOfMeta: revenuePercentageOfMeta,
    activeServicesCount: activeServices,
    canceledCount: canceledCount,
    canceledGrowthPercentage: canceledGrowth,
    serviceDistribution: distribution,
    monthlyRevenueLast6Months: monthlyRevenue,
    monthlyLabelsLast6Months: monthlyLabels,
    barberRanking: barberRanking,
  );
});
