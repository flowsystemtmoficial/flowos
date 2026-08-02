import 'dart:ui';
import 'package:flutter/material.dart';
import '../../../core/widgets/flow_app_bar_title.dart';
import 'package:go_router/go_router.dart';

class MembersDirectoryScreen extends StatelessWidget {
  const MembersDirectoryScreen({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: const FlowAppBarTitle(title: 'Membros', icon: Icons.people_outline, gradientColors: [Colors.purpleAccent, Colors.deepPurple]),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => context.pop(),
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 16),
              const Text(
                'Diretório de Pessoas',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Selecione uma categoria para visualizar',
                style: TextStyle(
                  fontSize: 16,
                  color: Colors.white54,
                ),
              ),
              const SizedBox(height: 32),
              Expanded(
                child: GridView.count(
                  shrinkWrap: true,
                  crossAxisCount: MediaQuery.of(context).size.width >= 1100
                      ? 4
                      : (MediaQuery.of(context).size.width >= 800
                          ? 3
                          : (MediaQuery.of(context).size.width >= 550 ? 2 : 2)),
                  mainAxisSpacing: 16,
                  crossAxisSpacing: 16,
                  childAspectRatio: MediaQuery.of(context).size.width >= 1100 
                      ? 2.0 
                      : (MediaQuery.of(context).size.width >= 800 
                          ? 1.6 
                          : (MediaQuery.of(context).size.width < 400 ? 0.85 : 1.15)),
                  children: [
                    _buildLinkCard(
                      context,
                      title: 'Todos os Registros',
                      subtitle: 'Visualizar todos',
                      icon: Icons.people_outline,
                      color: const Color(0xFF00F0FF),
                      onTap: () => context.push('/members/directory/list/all'),
                    ),
                    _buildLinkCard(
                      context,
                      title: 'Clientes',
                      subtitle: 'Base de clientes',
                      icon: Icons.star_border,
                      color: const Color(0xFF00F0FF),
                      onTap: () => context.push('/members/directory/list/cliente'),
                    ),
                    _buildLinkCard(
                      context,
                      title: 'Barbeiros',
                      subtitle: 'Equipe da barbearia',
                      icon: Icons.content_cut,
                      color: const Color(0xFF00F0FF),
                      onTap: () => context.push('/members/directory/list/barbeiro'),
                    ),
                    _buildLinkCard(
                      context,
                      title: 'Admins',
                      subtitle: 'Administradores do sistema',
                      icon: Icons.admin_panel_settings_outlined,
                      color: const Color(0xFF00F0FF),
                      onTap: () => context.push('/members/directory/list/admin'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLinkCard(
    BuildContext context, {
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12.0, sigmaY: 12.0),
        child: Container(
          decoration: BoxDecoration(
            color: const Color(0xFF09090B),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: const Color(0xFF1F2937),
              width: 1.0,
            ),
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(24),
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: color.withOpacity(0.1),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(icon, color: color, size: 28),
                        ),
                        Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white.withOpacity(0.03),
                            border: Border.all(
                              color: Colors.white.withOpacity(0.05),
                              width: 1,
                            ),
                          ),
                          child: const Icon(
                            Icons.chevron_right_rounded,
                            color: Colors.white54,
                            size: 20,
                          ),
                        ),
                      ],
                    ),
                    const Spacer(),
                    Text(
                      title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: Colors.white54,
                        fontSize: 12,
                        height: 1.3,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
