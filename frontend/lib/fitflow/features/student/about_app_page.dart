import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../core/auth/fitflow_localization.dart';
import '../../core/config/client_config.dart';
import '../../core/update/android_ota_config.dart';
import '../../core/update/android_ota_update_host.dart';
import '../../../core/config/app_config.dart';

class AboutAppPage extends ConsumerWidget {
  const AboutAppPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final size = MediaQuery.of(context).size;
    final loc = ref.watch(fitflowLocalizationProvider);

    return Scaffold(
      backgroundColor: const Color(0xFF000000),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white),
          onPressed: () => context.pop(),
        ),
        title: const Text(
          'Sobre o App',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18),
        ),
        centerTitle: true,
      ),
      body: Stack(
        children: [
          Positioned(
            top: size.height * 0.1,
            left: size.width * 0.15,
            child: Container(
              width: size.width * 0.7,
              height: size.width * 0.7,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    ClientConfig.primaryColor.withValues(alpha: 0.12),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 20),
                  Center(
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Container(
                          width: 120,
                          height: 120,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: ClientConfig.primaryColor.withValues(alpha: 0.05),
                            border: Border.all(
                              color: ClientConfig.primaryColor.withValues(alpha: 0.15),
                              width: 1,
                            ),
                          ),
                        ),
                        Container(
                          width: 100,
                          height: 100,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: const Color(0xFF1A1A1A),
                            border: Border.all(
                              color: ClientConfig.primaryColor.withValues(alpha: 0.3),
                              width: 1.5,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: ClientConfig.primaryColor.withValues(alpha: 0.2),
                                blurRadius: 15,
                                offset: const Offset(0, 5),
                              ),
                            ],
                          ),
                          padding: const EdgeInsets.all(16),
                          child: ClientConfig.logoUrl.isNotEmpty
                              ? Image.network(
                                  ClientConfig.logoUrl,
                                  fit: BoxFit.contain,
                                  errorBuilder: (context, error, stackTrace) => Image.asset(
                                    'assets/images/logo-atualizada.png',
                                    fit: BoxFit.contain,
                                    errorBuilder: (context, error, stackTrace) => Icon(
                                      Icons.sports_mma_rounded,
                                      color: ClientConfig.primaryColor,
                                      size: 48,
                                    ),
                                  ),
                                )
                              : Image.asset(
                                  'assets/images/logo-atualizada.png',
                                  fit: BoxFit.contain,
                                  errorBuilder: (context, error, stackTrace) => Icon(
                                    Icons.sports_mma_rounded,
                                    color: ClientConfig.primaryColor,
                                    size: 48,
                                  ),
                                ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    ClientConfig.appName,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(height: 6),
                  FutureBuilder<PackageInfo>(
                    future: PackageInfo.fromPlatform(),
                    builder: (context, snap) {
                      final info = snap.data;
                      final label = info == null
                          ? 'Carregando versão…'
                          : 'Versão ${info.version} (Build ${info.buildNumber})';
                      return Text(
                        label,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.5),
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 32),
                  _buildGlassCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'A Plataforma da sua ${loc.academyOrCt}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          loc.isMartialArts
                              ? 'O ${ClientConfig.appName} é o sistema definitivo para a evolução e gestão de Centros de Treinamento de Artes Marciais. Conectamos alunos e professores de forma moderna, inteligente e 100% digital.'
                              : 'O ${ClientConfig.appName} é o sistema definitivo para a evolução e gestão de academias. Conectamos alunos e instrutores de forma moderna, inteligente e 100% digital.',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.7),
                            fontSize: 13,
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (!kIsWeb &&
                      defaultTargetPlatform == TargetPlatform.android &&
                      AndroidOtaConfig.enabledForFlavor(Flavor.fitflow)) ...[
                    _buildGlassCard(
                      padding: EdgeInsets.zero,
                      child: const AndroidOtaCheckUpdateTile(),
                    ),
                    const SizedBox(height: 16),
                  ],
                  _buildGlassCard(
                    padding: EdgeInsets.zero,
                    child: Column(
                      children: [
                        _buildInfoTile(
                          icon: Icons.developer_mode_rounded,
                          title: 'Desenvolvido por',
                          value: 'FGA',
                        ),
                        _buildDivider(),
                        _buildInfoTile(
                          icon: Icons.gavel_rounded,
                          title: 'Termos de Uso',
                          value: 'Visualizar',
                          onTap: () {},
                        ),
                        _buildDivider(),
                        _buildInfoTile(
                          icon: Icons.privacy_tip_rounded,
                          title: 'Política de Privacidade',
                          value: 'Visualizar',
                          onTap: () {},
                        ),
                        _buildDivider(),
                        _buildInfoTile(
                          icon: Icons.alternate_email_rounded,
                          title: 'Suporte Técnico',
                          value: 'suporte@fgaos.com.br',
                          onTap: () {},
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 40),
                  Text(
                    '© 2026 ${ClientConfig.appName}. Todos os direitos reservados.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.3),
                      fontSize: 11,
                    ),
                  ),
                  const SizedBox(height: 20),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGlassCard({
    required Widget child,
    EdgeInsets padding = const EdgeInsets.all(16.0),
  }) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: const Color(0xFF121212),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.06),
          width: 1,
        ),
      ),
      child: child,
    );
  }

  Widget _buildInfoTile({
    required IconData icon,
    required String title,
    required String value,
    VoidCallback? onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: ClientConfig.primaryColor.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: ClientConfig.primaryColor, size: 18),
        ),
        title: Text(
          title,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 13,
            fontWeight: FontWeight.bold,
          ),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              value,
              style: const TextStyle(color: Colors.white54, fontSize: 12),
            ),
            if (onTap != null) ...[
              const SizedBox(width: 4),
              const Icon(
                Icons.arrow_forward_ios_rounded,
                color: Colors.white30,
                size: 12,
              ),
            ],
          ],
        ),
        onTap: onTap,
      ),
    );
  }

  Widget _buildDivider() {
    return Divider(
      color: Colors.white.withValues(alpha: 0.05),
      height: 1,
    );
  }
}
