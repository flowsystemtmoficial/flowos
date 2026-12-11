import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/auth/auth_provider.dart';
import '../plan_upgrade_bottom_sheet.dart';

class SponsorAddonUpgradeSheet extends ConsumerStatefulWidget {
  const SponsorAddonUpgradeSheet({super.key});

  static Future<bool?> show(BuildContext context) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => const SponsorAddonUpgradeSheet(),
    );
  }

  @override
  ConsumerState<SponsorAddonUpgradeSheet> createState() => _SponsorAddonUpgradeSheetState();
}

class _SponsorAddonUpgradeSheetState extends ConsumerState<SponsorAddonUpgradeSheet> {
  bool _loading = false;

  Future<void> _activateAddon() async {
    setState(() => _loading = true);
    try {
      final auth = ref.read(authNotifierProvider.notifier);
      final token = await auth.authService.getToken();
      if (token == null) throw Exception('Sessão expirada. Por favor, faça login novamente.');
      final client = auth.authService.client;

      final planData = await client.action('platformSubscription:getMyPlan', {'token': token}, true);
      final currentPlan = planData != null ? ((planData as Map)['planName'] ?? 'gratuito').toString() : 'gratuito';

      final res = await client.action('platformAddon:activateSponsors', {'token': token}, true);

      if (!mounted) return;
      setState(() => _loading = false);

      final map = res as Map?;
      if (map != null && map['success'] == true) {
        final subscriptionPaymentId = map['subscriptionPaymentId'] as String?;
        final pixData = {
          'mercadopagoQrCode': map['mercadopagoQrCode'],
          'mercadopagoQrCodeBase64': map['mercadopagoQrCodeBase64'],
          'amountCents': map['amountCents'],
        };

        Navigator.pop(context, false);

        if (mounted) {
          final paid = await showModalBottomSheet<bool>(
            context: context,
            isScrollControlled: true,
            backgroundColor: Colors.transparent,
            builder: (ctx) => PlanUpgradeBottomSheet(
              currentPlanName: currentPlan,
              initialPixData: pixData,
              initialSubscriptionPaymentId: subscriptionPaymentId,
              initialSelectedPlanId: 'sponsors-addon',
            ),
          );

          if (paid == true && mounted) {
            Navigator.pop(context, true);
          }
        }
      } else {
        throw Exception('Não foi possível gerar a cobrança de ativação.');
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao iniciar ativação: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    const primaryGold = Color(0xFFF59E0B);
    const accentAmber = Color(0xFFFFD700);

    return BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
      child: Container(
        height: MediaQuery.of(context).size.height * 0.85,
        decoration: BoxDecoration(
          color: const Color(0xFF120A00).withValues(alpha: 0.96),
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(32),
            topRight: Radius.circular(32),
          ),
          border: Border.all(
            color: primaryGold.withValues(alpha: 0.3),
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: primaryGold.withValues(alpha: 0.18),
              blurRadius: 40,
              offset: const Offset(0, -10),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(32),
            topRight: Radius.circular(32),
          ),
          child: Stack(
            children: [
              Positioned(
                top: -120,
                right: -40,
                child: Container(
                  width: 260,
                  height: 260,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        primaryGold.withValues(alpha: 0.35),
                        accentAmber.withValues(alpha: 0.08),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
              Column(
                children: [
                  const SizedBox(height: 16),
                  Center(
                    child: Container(
                      width: 50,
                      height: 5,
                      decoration: BoxDecoration(
                        color: Colors.white24,
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      children: [
                        Center(
                          child: Container(
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                              color: primaryGold.withValues(alpha: 0.12),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: primaryGold.withValues(alpha: 0.45),
                                width: 2,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: primaryGold.withValues(alpha: 0.35),
                                  blurRadius: 30,
                                  spreadRadius: 2,
                                ),
                              ],
                            ),
                            child: const Icon(
                              Icons.handshake_outlined,
                              color: Color(0xFFFFF7D6),
                              size: 48,
                            ),
                          ),
                        ),
                        const SizedBox(height: 24),
                        Center(
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [primaryGold, accentAmber],
                              ),
                              borderRadius: BorderRadius.circular(30),
                            ),
                            child: Text(
                              'ADICIONAL PREMIUM ⚡',
                              style: GoogleFonts.outfit(
                                color: const Color(0xFF1A1000),
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 1.5,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Patrocinadores & Visibilidade',
                          textAlign: TextAlign.center,
                          style: GoogleFonts.outfit(
                            color: Colors.white,
                            fontSize: 28,
                            fontWeight: FontWeight.bold,
                            height: 1.1,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'Monetize sua academia vendendo espaços de marca no site, telão de eventos e cards de luta — tudo centralizado em um só lugar.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.6),
                            fontSize: 14,
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 32),
                        _buildFeatureRow(
                          icon: Icons.tv_outlined,
                          title: 'Telão de Patrocinadores',
                          subtitle: 'Exiba logos em rotação automática durante eventos, seminários e graduações na TV da academia.',
                        ),
                        const SizedBox(height: 20),
                        _buildFeatureRow(
                          icon: Icons.language_outlined,
                          title: 'Vitrine no Site Público',
                          subtitle: 'Destaque marcas parceiras na página da academia e aumente o valor percebido da sua unidade.',
                        ),
                        const SizedBox(height: 20),
                        _buildFeatureRow(
                          icon: Icons.sports_mma_outlined,
                          title: 'Branding em Cards de Luta',
                          subtitle: 'Inclua patrocinadores nos cards de confrontos e entregue visibilidade real em campeonatos.',
                        ),
                        const SizedBox(height: 20),
                        _buildFeatureRow(
                          icon: Icons.workspace_premium_outlined,
                          title: 'Planos de Patrocínio',
                          subtitle: 'Crie pacotes Bronze, Prata e Ouro com benefícios personalizados para cada parceiro.',
                        ),
                        const SizedBox(height: 30),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0A0600),
                      border: Border(
                        top: BorderSide(
                          color: primaryGold.withValues(alpha: 0.2),
                          width: 1,
                        ),
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'ASSINATURA MENSAL',
                                style: GoogleFonts.outfit(
                                  color: primaryGold.withValues(alpha: 0.85),
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 1.2,
                                ),
                              ),
                              const SizedBox(height: 4),
                              const Row(
                                crossAxisAlignment: CrossAxisAlignment.baseline,
                                textBaseline: TextBaseline.alphabetic,
                                children: [
                                  Text(
                                    'R\$ 29,90',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 26,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  SizedBox(width: 4),
                                  Text(
                                    '/mês',
                                    style: TextStyle(
                                      color: Colors.white38,
                                      fontSize: 13,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 16),
                        ElevatedButton(
                          onPressed: _loading ? null : _activateAddon,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: primaryGold,
                            foregroundColor: const Color(0xFF1A1000),
                            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: _loading
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Color(0xFF1A1000),
                                  ),
                                )
                              : Text(
                                  'Ativar agora',
                                  style: GoogleFonts.outfit(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                  ),
                                ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFeatureRow({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: const Color(0xFFF59E0B).withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: const Color(0xFFF59E0B).withValues(alpha: 0.25),
            ),
          ),
          child: Icon(icon, color: const Color(0xFFFFD700), size: 22),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: GoogleFonts.outfit(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.55),
                  fontSize: 13,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
