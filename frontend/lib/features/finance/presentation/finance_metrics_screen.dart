import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:flow_os/core/config/app_config.dart';
import 'package:flow_os/core/widgets/flow_header.dart';
import 'package:flow_os/core/theme/flow_background.dart';
import '../../dashboard/data/dashboard_service.dart';
import '../../dashboard/presentation/widgets/glass_kpi_card.dart';
import '../../dashboard/presentation/widgets/financial_distribution_chart.dart';
import '../../dashboard/presentation/widgets/revenue_evolution_chart.dart';
import '../../dashboard/presentation/widgets/barber_ranking_card.dart';

class FinanceMetricsScreen extends ConsumerWidget {
  const FinanceMetricsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appConfig = ref.watch(appConfigProvider);
    final primaryColor = appConfig.primaryColor;
    final dashboardDataAsync = ref.watch(dashboardDataProvider);

    return FlowBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: FlowHeader(
          title: "Métricas Avançadas",
          icon: Icons.analytics_outlined,
          automaticallyImplyLeading: true,
        ),
        body: dashboardDataAsync.when(
          loading: () => const Center(child: CircularProgressIndicator(color: Colors.white)),
          error: (error, stack) => Center(
            child: Text(
              "Erro ao carregar métricas: $error",
              style: const TextStyle(color: Colors.red),
            ),
          ),
          data: (data) {
            final double rev = data.totalRevenueCurrentMonth;
            final String formattedRev = rev >= 1000.0 ? 'R\$ ${(rev / 1000.0).toStringAsFixed(1)}k' : 'R\$ ${rev.toStringAsFixed(0)}';
            final String appsGrowthText = "${data.appointmentsGrowthPercentage >= 0 ? '+' : ''}${data.appointmentsGrowthPercentage.toStringAsFixed(0)}% vs último mês";
            final String canceledGrowthText = "${data.canceledGrowthPercentage >= 0 ? '+' : ''}${data.canceledGrowthPercentage.toStringAsFixed(0)}% vs último mês";
            final String metaText = "${data.revenuePercentageOfMeta.toStringAsFixed(0)}% da meta (R\$ 10k)";

            return ListView(
              padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 16.0),
              children: [
                // KPIs Analíticos em Glassmorphism
                Wrap(
                  spacing: 16,
                  runSpacing: 16,
                  children: [
                    SizedBox(
                      width: (MediaQuery.of(context).size.width - 56) / 2,
                      child: GlassKpiCard(
                        title: "Agendamentos",
                        value: "${data.totalAppointmentsCurrentMonth}",
                        subtitle: appsGrowthText,
                        icon: Icons.calendar_today,
                        color: primaryColor,
                      ),
                    ),
                    SizedBox(
                      width: (MediaQuery.of(context).size.width - 56) / 2,
                      child: GlassKpiCard(
                        title: "Faturamento",
                        value: formattedRev,
                        subtitle: metaText,
                        icon: Icons.attach_money,
                        color: Colors.greenAccent,
                      ),
                    ),
                    SizedBox(
                      width: (MediaQuery.of(context).size.width - 56) / 2,
                      child: GlassKpiCard(
                        title: "Serviços Ativos",
                        value: "${data.activeServicesCount}",
                        subtitle: "Todos",
                        icon: Icons.content_cut,
                        color: Colors.purpleAccent,
                      ),
                    ),
                    SizedBox(
                      width: (MediaQuery.of(context).size.width - 56) / 2,
                      child: GlassKpiCard(
                        title: "Cancelados",
                        value: "${data.canceledCount}",
                        subtitle: canceledGrowthText,
                        icon: Icons.cancel_outlined,
                        color: Colors.redAccent,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 32),
                
                // Gráficos analíticos integrados
                FinancialDistributionChart(distribution: data.serviceDistribution),
                const SizedBox(height: 24),
                RevenueEvolutionChart(
                  revenueData: data.monthlyRevenueLast6Months,
                  labels: data.monthlyLabelsLast6Months,
                ),
                const SizedBox(height: 32),
                
                // Ranking dos Barbeiros do Dashboard Avançado
                BarberRankingCard(ranking: data.barberRanking),
                const SizedBox(height: 40),
              ],
            );
          },
        ),
      ),
    );
  }
}
