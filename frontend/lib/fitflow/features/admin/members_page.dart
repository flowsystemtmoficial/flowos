import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/widgets/animated_background.dart';

class MembersPage extends StatelessWidget {
  const MembersPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF000000),
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        flexibleSpace: ClipRect(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
            child: Container(
              decoration: BoxDecoration(
                color: Colors.transparent,
                border: Border(
                  bottom: BorderSide(
                    color: Colors.white.withValues(alpha: 0.08),
                    width: 1.0,
                  ),
                ),
              ),
            ),
          ),
        ),
        title: const Text(
          'Membros',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, letterSpacing: 0.2),
        ),
      ),
      body: AnimatedBackground(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 16),
                const Text(
                  'Diretório de Membros',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Selecione uma categoria para gerenciar',
                  style: TextStyle(
                    fontSize: 16,
                    color: Colors.white54,
                  ),
                ),
                const SizedBox(height: 32),
                Expanded(
                  child: GridView.count(
                    shrinkWrap: true,
                    crossAxisCount: MediaQuery.of(context).size.width >= 1100 ? 5 : (MediaQuery.of(context).size.width >= 800 ? 4 : (MediaQuery.of(context).size.width >= 550 ? 3 : 2)),
                    mainAxisSpacing: 16,
                    crossAxisSpacing: 16,
                    childAspectRatio: MediaQuery.of(context).size.width < 400 ? 0.85 : (MediaQuery.of(context).size.width < 600 ? 0.95 : 1.15),
                    children: [
                      _buildLinkCard(
                        context,
                        title: 'Todos os Membros',
                        subtitle: 'Visualizar todos',
                        icon: Icons.people_outline,
                        color: const Color(0xFF00F0FF),
                        imagePath: 'assets/capas/membros e alunos.png',
                        onTap: () => context.push('/admin/academia/membros/lista/todos'),
                      ),
                      _buildLinkCard(
                        context,
                        title: 'Alunos',
                        subtitle: 'Alunos matriculados',
                        icon: Icons.sports_mma,
                        color: const Color(0xFF00F0FF),
                        imagePath: 'assets/capas/membros e alunos.png',
                        onTap: () => context.push('/admin/academia/membros/lista/aluno'),
                      ),
                      _buildLinkCard(
                        context,
                        title: 'Instrutores',
                        subtitle: 'Professores da unidade',
                        icon: Icons.sports_outlined,
                        color: const Color(0xFF00F0FF),
                        imagePath: 'assets/capas/membros e alunos.png',
                        onTap: () => context.push('/admin/academia/membros/lista/instrutor'),
                      ),
                      _buildLinkCard(
                        context,
                        title: 'Admins',
                        subtitle: 'Administradores do sistema',
                        icon: Icons.admin_panel_settings_outlined,
                        color: const Color(0xFF00F0FF),
                        imagePath: 'assets/capas/membros e alunos.png',
                        onTap: () => context.push('/admin/academia/membros/lista/admin'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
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
    String? badgeText,
    Color? badgeColor,
    String? imagePath,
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
            image: imagePath != null
                ? DecorationImage(
                    image: AssetImage(imagePath),
                    fit: BoxFit.cover,
                    opacity: 0.15,
                  )
                : null,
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
                            color: color.withValues(alpha: 0.1),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(icon, color: color, size: 28),
                        ),
                        if (badgeText != null)
                          Flexible(
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: (badgeColor ?? color).withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: (badgeColor ?? color).withValues(alpha: 0.2),
                                  width: 1,
                                ),
                              ),
                              child: Text(
                                badgeText,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: badgeColor ?? color,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          )
                        else
                          Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.white.withValues(alpha: 0.03),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.05),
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
                        fontSize: 18,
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
