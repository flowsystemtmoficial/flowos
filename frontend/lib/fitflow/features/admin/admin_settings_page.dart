import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/widgets/touch_scale_effect.dart';
import '../../core/auth/auth_provider.dart';

class AdminSettingsPage extends ConsumerWidget {
  final VoidCallback? onShowEditProfile;
  final VoidCallback? onShowDeleteAccount;

  const AdminSettingsPage({
    super.key,
    this.onShowEditProfile,
    this.onShowDeleteAccount,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authNotifierProvider).currentUser;

    return Scaffold(
      backgroundColor: const Color(0xFF000000),
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white, size: 20),
          onPressed: () => context.pop(),
        ),
        title: const Text(
          'Configurações',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            letterSpacing: 0.2,
          ),
        ),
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
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20.0, 16.0, 20.0, 40.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 8),
              _buildGlassContainer(
                child: Column(
                  children: [
                    _buildActionTile(
                      title: 'Meu Perfil',
                      subtitle: 'Visualizar perfil completo, foto e bio',
                      icon: Icons.account_circle_outlined,
                      iconColor: const Color(0xFFFF6D00),
                      onTap: () {
                        context.push('/admin/perfil');
                      },
                    ),
                    Divider(
                      color: Colors.white.withValues(alpha: 0.05),
                      height: 1,
                    ),
                    _buildActionTile(
                      title: 'Alterar Senha de Acesso',
                      subtitle: 'Renovar credenciais de login',
                      icon: Icons.vpn_key_outlined,
                      iconColor: Colors.blueAccent,
                      onTap: () {
                        context.push('/admin/perfil/configuracoes/alterar-senha');
                      },
                    ),
                    Divider(
                      color: Colors.white.withValues(alpha: 0.05),
                      height: 1,
                    ),
                    _buildActionTile(
                      title: 'Preferências do App',
                      subtitle: 'Visualização, temas e comportamento',
                      icon: Icons.tune_outlined,
                      iconColor: const Color(0xFF00F0FF),
                      onTap: () {
                        context.push('/admin/perfil/preferencias');
                      },
                    ),
                    Divider(
                      color: Colors.white.withValues(alpha: 0.05),
                      height: 1,
                    ),
                    _buildActionTile(
                      title: 'Planos e Assinatura',
                      subtitle: (user?['platformPlan'] ?? 'basico') == 'pro'
                          ? 'Plano PRO Ativo - Ver detalhes da assinatura'
                          : 'Plano BÁSICO Ativo - Fazer upgrade para o PRO',
                      icon: Icons.card_membership_outlined,
                      iconColor: const Color(0xFFFF9F00),
                      onTap: () {
                        context.push('/admin/perfil/assinatura');
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              _buildGlassContainer(
                child: Column(
                  children: [
                    _buildActionTile(
                      title: 'Como gerenciar o CT (Tutorial)',
                      subtitle: 'Rever o tutorial guiado de administração',
                      icon: Icons.help_outline,
                      iconColor: Colors.amberAccent,
                      onTap: () {
                        context.push('/admin/perfil/onboarding', extra: {'isReplay': true});
                      },
                    ),
                    Divider(
                      color: Colors.white.withValues(alpha: 0.05),
                      height: 1,
                    ),
                    _buildActionTile(
                      title: 'Sobre o APP',
                      subtitle: 'Informações institucionais e versão',
                      icon: Icons.info_outline_rounded,
                      iconColor: Colors.blueAccent,
                      onTap: () {
                        context.push('/admin/perfil/sobre');
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              _buildGlassContainer(
                child: _buildActionTile(
                  title: 'Encerrar e Excluir Conta',
                  subtitle: 'Excluir permanentemente todos os dados',
                  icon: Icons.delete_forever_outlined,
                  iconColor: Colors.redAccent,
                  onTap: () {
                    if (onShowDeleteAccount != null) {
                      context.pop();
                      onShowDeleteAccount!();
                    } else {
                      context.push('/admin/perfil');
                    }
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildGlassContainer({required Widget child}) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12.0, sigmaY: 12.0),
        child: Container(
          decoration: BoxDecoration(
            color: const Color(0xFF16161C).withValues(alpha: 0.85),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.06),
              width: 1.0,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.2),
                blurRadius: 15,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: child,
        ),
      ),
    );
  }

  Widget _buildActionTile({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color iconColor,
    required VoidCallback onTap,
  }) {
    return TouchScaleEffect(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: iconColor.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: iconColor, size: 20),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: GoogleFonts.outfit(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: GoogleFonts.inter(
                      color: Colors.white.withValues(alpha: 0.6),
                      fontSize: 11,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: iconColor.withValues(alpha: 0.1),
                border: Border.all(
                  color: iconColor.withValues(alpha: 0.15),
                  width: 1,
                ),
              ),
              child: Icon(
                Icons.chevron_right_rounded,
                color: iconColor,
                size: 16,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
