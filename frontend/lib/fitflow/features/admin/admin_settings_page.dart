import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class AdminSettingsPage extends StatelessWidget {
  final VoidCallback onShowEditProfile;
  final VoidCallback onShowChangePassword;
  final VoidCallback onShowDeleteAccount;

  const AdminSettingsPage({
    super.key,
    required this.onShowEditProfile,
    required this.onShowChangePassword,
    required this.onShowDeleteAccount,
  });

  @override
  Widget build(BuildContext context) {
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
              const Text(
                'CONTA E SEGURANÇA',
                style: TextStyle(
                  color: Colors.white54,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(height: 8),
              _buildGlassContainer(
                child: Column(
                  children: [
                    _buildActionTile(
                      title: 'Dados Cadastrais',
                      subtitle: 'Editar informações de perfil do administrador',
                      icon: Icons.person_outline,
                      iconColor: const Color(0xFFFF6D00),
                      onTap: () {
                        // Fecha a tela de configurações e depois abre o modal
                        context.pop();
                        onShowEditProfile();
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
                        context.pop();
                        onShowChangePassword();
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              const Text(
                'GERENCIAMENTO DO CT',
                style: TextStyle(
                  color: Colors.white54,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(height: 8),
              _buildGlassContainer(
                child: Column(
                  children: [
                    _buildActionTile(
                      title: 'Administradores do CT',
                      subtitle: 'Gerenciar e adicionar administradores da academia',
                      icon: Icons.admin_panel_settings_outlined,
                      iconColor: Colors.deepOrangeAccent,
                      onTap: () {
                        context.push('/admin/perfil/configuracoes/admins');
                      },
                    ),
                    Divider(
                      color: Colors.white.withValues(alpha: 0.05),
                      height: 1,
                    ),
                    _buildActionTile(
                      title: 'Configurações do CT',
                      subtitle: 'Editar dados cadastrais do Centro de Treinamento',
                      icon: Icons.storefront_outlined,
                      iconColor: const Color(0xFFFF6D00),
                      onTap: () {
                        context.push('/admin/perfil/configuracoes/geral');
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              const Text(
                'ZONA DE PERIGO',
                style: TextStyle(
                  color: Colors.redAccent,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.2,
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
                    context.pop();
                    onShowDeleteAccount();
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
        filter: ImageFilter.blur(sigmaX: 16.0, sigmaY: 16.0),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.03),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.08),
              width: 1.0,
            ),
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
    return Material(
      color: Colors.transparent,
      child: InkWell(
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
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: Colors.white38,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: Colors.white24),
            ],
          ),
        ),
      ),
    );
  }
}
