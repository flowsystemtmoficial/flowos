import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/flow_header.dart';
import '../../../core/config/app_config.dart';

class GrillAllReportsScreen extends ConsumerWidget {
  const GrillAllReportsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appConfig = ref.watch(appConfigProvider);
    final primaryColor = appConfig.primaryColor;

    final reports = [
      {'title': 'Relatório de Vendas', 'icon': Icons.point_of_sale},
      {'title': 'Relatório de Vendas por Produto', 'icon': Icons.fastfood},
      {'title': 'Relatório de Cancelamento de Vendas', 'icon': Icons.cancel_presentation},
      {'title': 'Curva ABC das Vendas', 'icon': Icons.sort},
      {'title': 'Mapa de Vendas', 'icon': Icons.map},
      {'title': 'Relatório de Taxas por Funcionário', 'icon': Icons.people},
      {'title': 'Relatório de Caixa', 'icon': Icons.account_balance_wallet},
      {'title': 'Relatório de Pagamentos', 'icon': Icons.payment},
      {'title': 'Relatório de Produtos', 'icon': Icons.inventory_2},
    ];

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: const FlowHeader(
        title: 'Relatórios',
        icon: Icons.analytics,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: LayoutBuilder(
          builder: (context, constraints) {
            int crossAxisCount = 2;
            if (constraints.maxWidth > 800) {
              crossAxisCount = 4;
            } else if (constraints.maxWidth > 500) {
              crossAxisCount = 3;
            }

            return GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: crossAxisCount,
                crossAxisSpacing: 16,
                mainAxisSpacing: 16,
                childAspectRatio: 1.1,
              ),
              itemCount: reports.length,
              itemBuilder: (context, index) {
                final report = reports[index];
                return _ReportCard(
                  title: report['title'] as String,
                  icon: report['icon'] as IconData,
                  primaryColor: primaryColor,
                  onTap: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Em breve: ${report['title']}')),
                    );
                  },
                );
              },
            );
          },
        ),
      ),
    );
  }
}

class _ReportCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color primaryColor;
  final VoidCallback onTap;

  const _ReportCard({
    required this.title,
    required this.icon,
    required this.primaryColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            splashColor: primaryColor.withOpacity(0.2),
            highlightColor: primaryColor.withOpacity(0.1),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF161B22).withOpacity(0.6),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.white.withOpacity(0.05)),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: primaryColor.withOpacity(0.1),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      icon,
                      color: primaryColor,
                      size: 32,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
