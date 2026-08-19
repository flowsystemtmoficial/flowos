import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/auth/auth_service.dart';
import '../../../../core/config/app_config.dart';
import '../../../../core/widgets/flow_header.dart';
import 'widgets/glass_kpi_card.dart';
import 'widgets/financial_distribution_chart.dart';
import 'widgets/revenue_evolution_chart.dart';
import 'widgets/barber_ranking_card.dart';
import '../data/dashboard_service.dart';
import 'agenda_os_plans_provider.dart';

class AdvancedDashboardScreen extends ConsumerWidget {
  const AdvancedDashboardScreen({super.key});

  String _getGreeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return "Bom dia";
    if (hour < 18) return "Boa tarde";
    return "Boa noite";
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appConfig = ref.watch(appConfigProvider);
    final primaryColor = appConfig.primaryColor;
    final appName = appConfig.appName;
    
    final planExpired = ref.watch(agendaOsPlanExpiredProvider);
    if (planExpired) {
      return Scaffold(
        backgroundColor: Colors.transparent,
        appBar: FlowHeader(
          title: appName,
          icon: appConfig.isGrill ? Icons.restaurant : Icons.cut,
          automaticallyImplyLeading: false,
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.redAccent.withValues(alpha: 0.1),
                    border: Border.all(
                      color: Colors.redAccent.withValues(alpha: 0.3),
                      width: 2,
                    ),
                  ),
                  child: const Icon(
                    Icons.warning_amber_rounded,
                    size: 64,
                    color: Colors.redAccent,
                  ),
                ),
                const SizedBox(height: 24),
                const Text(
                  'Sua Assinatura Expirou',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'O período de testes gratuito de 7 dias ou a validade do seu plano acabou.\n\nAssine agora o plano Básico ou Premium para continuar utilizando o AgendaOS!',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 14,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 32),
                GestureDetector(
                  onTap: () => context.push('/plans'),
                  child: Container(
                    height: 50,
                    width: 200,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF00F0FF), Color(0xFF7B2FFF)],
                      ),
                      borderRadius: BorderRadius.circular(25),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF00F0FF).withValues(alpha: 0.3),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: const Center(
                      child: Text(
                        "Ver Planos",
                        style: TextStyle(
                          color: Colors.black,
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final currentUser = ref.watch(currentUserProvider);
    final String userName = currentUser?.email != null 
        ? currentUser!.email.split('@')[0].replaceFirst(RegExp(r'^[a-z]'), currentUser.email[0].toUpperCase())
        : "Barbeiro";
    final String greeting = _getGreeting();

    final dashboardDataAsync = ref.watch(dashboardDataProvider);

    return Scaffold(
      backgroundColor: Colors.transparent, // Deixa a imagem do app transparecer
      appBar: FlowHeader(
        title: appName,
        icon: appConfig.isGrill ? Icons.restaurant : Icons.cut,
        automaticallyImplyLeading: false,
      ),
      body: SafeArea(
        bottom: false,
        child: dashboardDataAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, stack) => Center(child: Text("Erro ao carregar dados do dashboard: $error")),
          data: (data) {
            final double rev = data.totalRevenueCurrentMonth;
            final String formattedRev = rev >= 1000.0 ? 'R\$ ${(rev / 1000.0).toStringAsFixed(1)}k' : 'R\$ ${rev.toStringAsFixed(0)}';
            final String appsGrowthText = "${data.appointmentsGrowthPercentage >= 0 ? '+' : ''}${data.appointmentsGrowthPercentage.toStringAsFixed(0)}% vs último mês";
            final String canceledGrowthText = "${data.canceledGrowthPercentage >= 0 ? '+' : ''}${data.canceledGrowthPercentage.toStringAsFixed(0)}% vs último mês";
            final String metaText = "${data.revenuePercentageOfMeta.toStringAsFixed(0)}% da meta (R\$ 10k)";

            return LayoutBuilder(
              builder: (context, constraints) {
                final isWeb = constraints.maxWidth >= 800;
                
                return SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // --- Home Hero ---
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(3),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(
                                colors: [primaryColor, primaryColor.withValues(alpha: 0.5)],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: primaryColor.withValues(alpha: 0.3),
                                  blurRadius: 16,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: CircleAvatar(
                              radius: 32,
                              backgroundColor: const Color(0xFF1A1A1A),
                              child: Text(
                                userName.isNotEmpty ? userName.substring(0, 1).toUpperCase() : 'B',
                                style: TextStyle(
                                  color: primaryColor,
                                  fontSize: 28,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 18),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                RichText(
                                  text: TextSpan(
                                    children: [
                                      TextSpan(
                                        text: '$greeting, ',
                                        style: const TextStyle(
                                          fontSize: 24,
                                          color: Colors.white70,
                                          fontWeight: FontWeight.w300,
                                        ),
                                      ),
                                      TextSpan(
                                        text: '$userName! ✂️',
                                        style: const TextStyle(
                                          fontSize: 24,
                                          fontWeight: FontWeight.w900,
                                          color: Colors.white,
                                          letterSpacing: -0.5,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  "Bem-vindo ao seu painel de controle",
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: Colors.white.withValues(alpha: 0.6),
                                    fontWeight: FontWeight.w400,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 32),

                      // --- KPIs Glassmorphism ---
                      const Text(
                        "Visão Geral (Mês Atual)",
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 16),
                      
                      if (isWeb)
                        Row(
                          children: [
                            Expanded(child: GlassKpiCard(
                              title: "Agendamentos",
                              value: "${data.totalAppointmentsCurrentMonth}",
                              subtitle: appsGrowthText,
                              icon: Icons.calendar_today,
                              color: primaryColor,
                            )),
                            const SizedBox(width: 16),
                            Expanded(child: GlassKpiCard(
                              title: "Faturamento",
                              value: formattedRev,
                              subtitle: metaText,
                              icon: Icons.attach_money,
                              color: Colors.greenAccent,
                            )),
                            const SizedBox(width: 16),
                            Expanded(child: GlassKpiCard(
                              title: "Serviços Ativos",
                              value: "${data.activeServicesCount}",
                              subtitle: "Todos disponíveis",
                              icon: Icons.content_cut,
                              color: Colors.purpleAccent,
                            )),
                            const SizedBox(width: 16),
                            Expanded(child: GlassKpiCard(
                              title: "Cancelados",
                              value: "${data.canceledCount}",
                              subtitle: canceledGrowthText,
                              icon: Icons.cancel_outlined,
                              color: Colors.redAccent,
                            )),
                          ],
                        )
                      else
                        Wrap(
                          spacing: 16,
                          runSpacing: 16,
                          children: [
                            SizedBox(
                              width: (constraints.maxWidth - 56) / 2, // 2 cards por linha
                              child: GlassKpiCard(
                                title: "Agendamentos",
                                value: "${data.totalAppointmentsCurrentMonth}",
                                subtitle: appsGrowthText,
                                icon: Icons.calendar_today,
                                color: primaryColor,
                              ),
                            ),
                            SizedBox(
                              width: (constraints.maxWidth - 56) / 2,
                              child: GlassKpiCard(
                                title: "Faturamento",
                                value: formattedRev,
                                subtitle: metaText,
                                icon: Icons.attach_money,
                                color: Colors.greenAccent,
                              ),
                            ),
                            SizedBox(
                              width: (constraints.maxWidth - 56) / 2,
                              child: GlassKpiCard(
                                title: "Serviços Ativos",
                                value: "${data.activeServicesCount}",
                                subtitle: "Todos",
                                icon: Icons.content_cut,
                                color: Colors.purpleAccent,
                              ),
                            ),
                            SizedBox(
                              width: (constraints.maxWidth - 56) / 2,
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

                      // --- Gráficos ---
                      if (isWeb)
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              flex: 1, // Pizza toma 1/3
                              child: FinancialDistributionChart(distribution: data.serviceDistribution),
                            ),
                            const SizedBox(width: 24),
                            Expanded(
                              flex: 2, // Linha toma 2/3
                              child: RevenueEvolutionChart(
                                revenueData: data.monthlyRevenueLast6Months,
                                labels: data.monthlyLabelsLast6Months,
                              ),
                            ),
                          ],
                        )
                      else
                        Column(
                          children: [
                            FinancialDistributionChart(distribution: data.serviceDistribution),
                            const SizedBox(height: 24),
                            RevenueEvolutionChart(
                              revenueData: data.monthlyRevenueLast6Months,
                              labels: data.monthlyLabelsLast6Months,
                            ),
                          ],
                        ),
                      
                      const SizedBox(height: 32),
                      BarberRankingCard(ranking: data.barberRanking),
                      
                      const SizedBox(height: 80), // Padding extra para o BottomNav/FAB
                    ],
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
