import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/widgets/touch_scale_effect.dart';
import '../../core/auth/auth_provider.dart';
import '../../core/auth/admin_access.dart';
import '../../core/theme/org_brand_colors.dart';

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
    final isInstructor = isInstructorUser(user);
    final brand = OrgBrandColors.fromRef(ref);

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
              _buildFeaturedCard(
                context: context,
                category: 'DADOS DE ACESSO',
                title: 'Minha Conta',
                subtitle: 'Visualizar dados da minha conta, foto e biografia',
                imagePath: 'assets/capas/fitflow_perfil.jpeg',
                accentColor: brand.primary,
                onTap: () => context.push('/admin/perfil'),
              ),
              const SizedBox(height: 16),
              _buildFeaturedCard(
                context: context,
                category: 'PERSONALIZAÇÃO',
                title: 'Preferências do App',
                subtitle: 'Visualização, temas e comportamento do aplicativo',
                imagePath: 'assets/preferenciasapp.png',
                accentColor: brand.secondary,
                onTap: () => context.push('/admin/perfil/preferencias'),
              ),
              if (!isInstructor) ...[
                const SizedBox(height: 16),
                _buildFeaturedCard(
                  context: context,
                  category: 'COBRANÇA E UPGRADE',
                  title: 'Planos e Assinatura',
                  subtitle: (user?['platformPlan'] ?? 'basico') == 'pro'
                      ? 'Plano PRO Ativo - Ver detalhes da assinatura'
                      : 'Plano BÁSICO Ativo - Fazer upgrade para o PRO',
                  imagePath: 'assets/planoseassinatura.png',
                  accentColor: brand.primary,
                  onTap: () => context.push('/admin/perfil/assinatura'),
                ),
                const SizedBox(height: 16),
                _buildFeaturedCard(
                  context: context,
                  category: 'INTEGRAÇÃO FINANCEIRA',
                  title: 'Conexão Mercado Pago',
                  subtitle: 'Conecte sua conta para receber mensalidades de alunos diretamente',
                  imagePath: 'assets/mercadopago.png',
                  accentColor: brand.secondary,
                  onTap: () => context.push('/admin/perfil/integracoes/mercado-pago'),
                ),
              ],
              const SizedBox(height: 16),
              _buildFeaturedCard(
                context: context,
                category: 'SOBRE O SISTEMA',
                title: 'Sobre o APP',
                subtitle: 'Informações institucionais, licenças e versão',
                imagePath: 'assets/capas/fitflow_sobreoapp.jpeg',
                accentColor: brand.primary,
                onTap: () => context.push('/admin/perfil/sobre'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFeaturedCard({
    required BuildContext context,
    required String category,
    required String title,
    required String subtitle,
    required String imagePath,
    required VoidCallback onTap,
    required Color accentColor,
  }) {
    return TouchScaleEffect(
      onTap: onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12.0, sigmaY: 12.0),
          child: Container(
            height: 130,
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
            child: Stack(
              children: [
                Positioned.fill(
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: FractionallySizedBox(
                      widthFactor: 0.65,
                      child: ShaderMask(
                        shaderCallback: (rect) {
                          return LinearGradient(
                            begin: Alignment.centerRight,
                            end: Alignment.centerLeft,
                            colors: [
                              Colors.black.withValues(alpha: 0.65),
                              Colors.transparent,
                            ],
                          ).createShader(rect);
                        },
                        blendMode: BlendMode.dstIn,
                        child: Image.asset(
                          imagePath,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) {
                            return const SizedBox.shrink();
                          },
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned.fill(
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: onTap,
                      borderRadius: BorderRadius.circular(24),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 22.0, vertical: 16.0),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    category.toUpperCase(),
                                    style: GoogleFonts.inter(
                                      color: accentColor,
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 1.5,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    title,
                                    style: GoogleFonts.outfit(
                                      color: Colors.white,
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                      letterSpacing: -0.2,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    subtitle,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.inter(
                                      color: Colors.white.withValues(alpha: 0.6),
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w400,
                                      height: 1.25,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 16),
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: accentColor.withValues(alpha: 0.1),
                                border: Border.all(
                                  color: accentColor.withValues(alpha: 0.15),
                                  width: 1,
                                ),
                              ),
                              child: Icon(
                                Icons.chevron_right_rounded,
                                color: accentColor,
                                size: 20,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
