import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/auth/auth_provider.dart';
import '../plan_upgrade_bottom_sheet.dart';

class EventAddonUpgradeSheet extends ConsumerStatefulWidget {
  const EventAddonUpgradeSheet({super.key});

  static Future<bool?> show(BuildContext context) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => const EventAddonUpgradeSheet(),
    );
  }

  @override
  ConsumerState<EventAddonUpgradeSheet> createState() => _EventAddonUpgradeSheetState();
}

class _EventAddonUpgradeSheetState extends ConsumerState<EventAddonUpgradeSheet> {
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

      final res = await client.action('platformAddon:activateEvents', {'token': token}, true);
      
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

        // Fecha a sheet promocional
        Navigator.pop(context, false);

        // Abre a sheet de pagamento PIX
        if (mounted) {
          final paid = await showModalBottomSheet<bool>(
            context: context,
            isScrollControlled: true,
            backgroundColor: Colors.transparent,
            builder: (ctx) => PlanUpgradeBottomSheet(
              currentPlanName: currentPlan,
              initialPixData: pixData,
              initialSubscriptionPaymentId: subscriptionPaymentId,
              initialSelectedPlanId: 'events-addon',
            ),
          );
          
          if (paid == true) {
            // Se pagou com sucesso, retorna true para recarregar a tela
            if (mounted) {
              Navigator.pop(context, true);
            }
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
    const primaryPurple = Color(0xFF9333EA);
    const accentPink = Color(0xFFEC4899);

    return BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
      child: Container(
        height: MediaQuery.of(context).size.height * 0.85,
        decoration: BoxDecoration(
          color: const Color(0xFF0F0B21).withValues(alpha: 0.95),
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(32),
            topRight: Radius.circular(32),
          ),
          border: Border.all(
            color: primaryPurple.withValues(alpha: 0.25),
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: primaryPurple.withValues(alpha: 0.15),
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
              // Efeito de gradiente brilhante no topo
              Positioned(
                top: -150,
                left: MediaQuery.of(context).size.width * 0.1,
                right: MediaQuery.of(context).size.width * 0.1,
                child: Container(
                  height: 300,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        primaryPurple.withValues(alpha: 0.4),
                        accentPink.withValues(alpha: 0.1),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),

              Column(
                children: [
                  const SizedBox(height: 16),
                  // Barra de fechar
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

                  // Título & Cabeçalho Promocional
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      children: [
                        // Ícone Épico com Glow
                        Center(
                          child: Container(
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                              color: primaryPurple.withValues(alpha: 0.12),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: primaryPurple.withValues(alpha: 0.4),
                                width: 2,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: primaryPurple.withValues(alpha: 0.3),
                                  blurRadius: 30,
                                  spreadRadius: 2,
                                ),
                              ],
                            ),
                            child: const Icon(
                              Icons.emoji_events_outlined,
                              color: Color(0xFFF3E8FF),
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
                                colors: [primaryPurple, accentPink],
                              ),
                              borderRadius: BorderRadius.circular(30),
                            ),
                            child: Text(
                              'ADICIONAL PREMIUM ⚡',
                              style: GoogleFonts.outfit(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 1.5,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),

                        Text(
                          'Eventos & Graduações',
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
                          'Organize torneios, exames de faixas, controle presenças e venda inscrições com facilidade no portal da sua academia.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.6),
                            fontSize: 14,
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 32),

                        // Lista de Benefícios de Impacto
                        _buildFeatureRow(
                          context: context,
                          icon: Icons.workspace_premium_outlined,
                          title: 'Exames de Faixas & Graduações',
                          subtitle: 'Gerencie o progresso dos alunos, históricos de faixas e pontuações de forma 100% digital.',
                        ),
                        const SizedBox(height: 20),
                        _buildFeatureRow(
                          context: context,
                          icon: Icons.pix_outlined,
                          title: 'Venda de Inscrições Facilitada',
                          subtitle: 'Crie links de pagamento Pix automáticos para ingressos de eventos, cursos e seminários.',
                        ),
                        const SizedBox(height: 20),
                        _buildFeatureRow(
                          context: context,
                          icon: Icons.account_tree_outlined,
                          title: 'Chaves de Torneios Automáticas',
                          subtitle: 'Gere chaves de confrontos e lutas de forma automática e organize torneios profissionais.',
                        ),
                        const SizedBox(height: 20),
                        _buildFeatureRow(
                          context: context,
                          icon: Icons.badge_outlined,
                          title: 'Certificados Digitais Inclusos',
                          subtitle: 'Emita certificados personalizados com apenas um clique para todos os participantes aprovados.',
                        ),
                        const SizedBox(height: 30),
                      ],
                    ),
                  ),

                  // Área Fixa de Preço & Ação no rodapé
                  Container(
                    padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
                    decoration: BoxDecoration(
                      color: const Color(0xFF07040F),
                      border: Border(
                        top: BorderSide(
                          color: primaryPurple.withValues(alpha: 0.2),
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
                                  color: primaryPurple.withValues(alpha: 0.8),
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 1.2,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.baseline,
                                textBaseline: TextBaseline.alphabetic,
                                children: [
                                  Text(
                                    'R\$ 39,90',
                                    style: GoogleFonts.outfit(
                                      color: Colors.white,
                                      fontSize: 26,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    '/mês',
                                    style: TextStyle(
                                      color: Colors.white.withValues(alpha: 0.4),
                                      fontSize: 13,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: ElevatedButton(
                            onPressed: _loading ? null : _activateAddon,
                            style: ElevatedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                              backgroundColor: primaryPurple,
                              foregroundColor: Colors.white,
                              elevation: 8,
                              shadowColor: primaryPurple.withValues(alpha: 0.4),
                            ),
                            child: _loading
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.5,
                                      valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                    ),
                                  )
                                : Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Text(
                                        'Ativar Agora',
                                        style: GoogleFonts.outfit(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 15,
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      const Icon(Icons.flash_on, size: 16),
                                    ],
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
    required BuildContext context,
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    const primaryPurple = Color(0xFF9333EA);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: primaryPurple.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: primaryPurple.withValues(alpha: 0.2),
            ),
          ),
          child: Icon(
            icon,
            color: const Color(0xFFC084FC),
            size: 20,
          ),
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
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.5),
                  fontSize: 12,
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
