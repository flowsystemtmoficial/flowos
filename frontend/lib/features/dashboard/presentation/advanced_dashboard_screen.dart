import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/config/app_config.dart';
import 'widgets/glass_kpi_card.dart';
import 'widgets/financial_distribution_chart.dart';
import 'widgets/revenue_evolution_chart.dart';

class AdvancedDashboardScreen extends ConsumerWidget {
  const AdvancedDashboardScreen({Key? key}) : super(key: key);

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
    
    final String userName = "Barbeiro";
    final String greeting = _getGreeting();

    return Scaffold(
      backgroundColor: Colors.transparent, // Deixa a imagem do app transparecer
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Row(
          children: [
            CircleAvatar(
              backgroundColor: primaryColor.withOpacity(0.2),
              radius: 16,
              child: Icon(Icons.cut, size: 16, color: primaryColor),
            ),
            const SizedBox(width: 12),
            Text(
              appName,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings_outlined, color: Colors.grey),
            onPressed: () => context.push('/settings'),
            tooltip: 'Configurações',
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        bottom: false,
        child: LayoutBuilder(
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
                            colors: [primaryColor, primaryColor.withOpacity(0.5)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: primaryColor.withOpacity(0.3),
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
                                color: Colors.white.withOpacity(0.6),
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
                          value: "128",
                          subtitle: "+12% vs último mês",
                          icon: Icons.calendar_today,
                          color: primaryColor,
                        )),
                        const SizedBox(width: 16),
                        const Expanded(child: GlassKpiCard(
                          title: "Faturamento",
                          value: "R\$ 8.4k",
                          subtitle: "Meta: R\$ 10k",
                          icon: Icons.attach_money,
                          color: Colors.greenAccent,
                        )),
                        const SizedBox(width: 16),
                        const Expanded(child: GlassKpiCard(
                          title: "Serviços Ativos",
                          value: "14",
                          subtitle: "Todos disponíveis",
                          icon: Icons.content_cut,
                          color: Colors.purpleAccent,
                        )),
                        const SizedBox(width: 16),
                        const Expanded(child: GlassKpiCard(
                          title: "Cancelados",
                          value: "3",
                          subtitle: "-2% vs último mês",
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
                            value: "128",
                            subtitle: "+12% vs último",
                            icon: Icons.calendar_today,
                            color: primaryColor,
                          ),
                        ),
                        SizedBox(
                          width: (constraints.maxWidth - 56) / 2,
                          child: const GlassKpiCard(
                            title: "Faturamento",
                            value: "R\$ 8.4k",
                            subtitle: "Meta: R\$ 10k",
                            icon: Icons.attach_money,
                            color: Colors.greenAccent,
                          ),
                        ),
                        SizedBox(
                          width: (constraints.maxWidth - 56) / 2,
                          child: const GlassKpiCard(
                            title: "Serviços Ativos",
                            value: "14",
                            subtitle: "Todos",
                            icon: Icons.content_cut,
                            color: Colors.purpleAccent,
                          ),
                        ),
                        SizedBox(
                          width: (constraints.maxWidth - 56) / 2,
                          child: const GlassKpiCard(
                            title: "Cancelados",
                            value: "3",
                            subtitle: "-2% vs último",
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
                      children: const [
                        Expanded(
                          flex: 1, // Pizza toma 1/3
                          child: FinancialDistributionChart(),
                        ),
                        SizedBox(width: 24),
                        Expanded(
                          flex: 2, // Linha toma 2/3
                          child: RevenueEvolutionChart(),
                        ),
                      ],
                    )
                  else
                    Column(
                      children: const [
                        FinancialDistributionChart(),
                        SizedBox(height: 24),
                        RevenueEvolutionChart(),
                      ],
                    ),
                  
                  const SizedBox(height: 80), // Padding extra para o BottomNav/FAB
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
