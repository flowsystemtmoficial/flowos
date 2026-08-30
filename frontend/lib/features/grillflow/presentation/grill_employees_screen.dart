import 'dart:ui';
import 'package:flutter/material.dart';
import 'grill_theme.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/flow_background.dart';
import '../../../core/widgets/flow_header.dart';


class GrillEmployeesScreen extends StatelessWidget {
  const GrillEmployeesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return FlowBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: FlowHeader(
        title: 'Gerenciar Equipe',
        icon: Icons.people_outline,
        automaticallyImplyLeading: false,
        leading: Builder(
          builder: (context) => IconButton(
            icon: const Icon(Icons.arrow_back, color: Colors.white),
            onPressed: () => context.pop(),
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.person_add, color: Colors.white),
            onPressed: () => context.push('/grillflow/equipe/novo'),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: MediaQuery.of(context).size.width >= 1100 ? 5 : (MediaQuery.of(context).size.width >= 800 ? 4 : (MediaQuery.of(context).size.width >= 550 ? 3 : 2)),
                mainAxisSpacing: 16,
                crossAxisSpacing: 16,
                childAspectRatio: 0.9,
                children: [
                  _buildLinkCard(
                    title: 'Todos',
                    subtitle: 'Todos os funcionários',
                    icon: Icons.groups,
                    color: Colors.white,
                    onTap: () => context.push('/grillflow/equipe/Todos'),
                    imagePath: 'assets/capas/grillflow/todos_equipe.jpg',
                  ),
                  _buildLinkCard(
                    title: 'Garçom',
                    subtitle: 'Atendimento e salão',
                    icon: Icons.room_service,
                    color: Colors.grey,
                    onTap: () => context.push('/grillflow/equipe/Garçom'),
                    imagePath: 'assets/capas/grillflow/garcom_equipe.jpg',
                  ),
                  _buildLinkCard(
                    title: 'Churrasqueiro',
                    subtitle: 'Especialistas na grelha',
                    icon: Icons.local_fire_department,
                    color: grillPrimary(context),
                    onTap: () => context.push('/grillflow/equipe/Churrasqueiro'),
                    imagePath: 'assets/capas/grillflow/churrasqueiro_equipe.jpg',
                  ),
                  _buildLinkCard(
                    title: 'Caixa',
                    subtitle: 'Pagamentos e fechamento',
                    icon: Icons.point_of_sale,
                    color: Colors.blueAccent,
                    onTap: () => context.push('/grillflow/equipe/Caixa'),
                    imagePath: 'assets/capas/grillflow/caixa_equipe.jpg',
                  ),
                  _buildLinkCard(
                    title: 'Gerente',
                    subtitle: 'Administração geral',
                    icon: Icons.admin_panel_settings,
                    color: Colors.purpleAccent,
                    onTap: () => context.push('/grillflow/equipe/Gerente'),
                    imagePath: 'assets/capas/grillflow/gerente_equipe.jpg',
                  ),
                ],
              ),
              const SizedBox(height: 120),
            ],
          ),
        ),
      ),
    ));
  }

  Widget _buildLinkCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
    String? imagePath,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12.0, sigmaY: 12.0),
          child: Container(
            decoration: BoxDecoration(
              color: imagePath == null ? const Color(0xFF09090B).withValues(alpha: 0.8) : null,
              image: imagePath != null
                  ? DecorationImage(
                      image: AssetImage(imagePath),
                      fit: BoxFit.cover,
                      colorFilter: ColorFilter.mode(
                        Colors.black.withValues(alpha: 0.6),
                        BlendMode.darken,
                      ),
                    )
                  : null,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: const Color(0xFF1F2937),
                width: 1.0,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.2),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, color: color, size: 36),
                const Spacer(),
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: Colors.white60,
                    fontSize: 13,
                    height: 1.4,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
