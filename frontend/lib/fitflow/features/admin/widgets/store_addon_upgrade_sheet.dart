import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/auth/auth_provider.dart';
import '../plan_upgrade_bottom_sheet.dart';

class StoreAddonUpgradeSheet extends ConsumerStatefulWidget {
  const StoreAddonUpgradeSheet({super.key});

  static Future<bool?> show(BuildContext context) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => const StoreAddonUpgradeSheet(),
    );
  }

  @override
  ConsumerState<StoreAddonUpgradeSheet> createState() => _StoreAddonUpgradeSheetState();
}

class _StoreAddonUpgradeSheetState extends ConsumerState<StoreAddonUpgradeSheet> {
  bool _loading = false;
  static const _green = Color(0xFF10B981);
  static const _mint = Color(0xFF34D399);

  Future<void> _activateAddon() async {
    setState(() => _loading = true);
    try {
      final auth = ref.read(authNotifierProvider.notifier);
      final token = await auth.authService.getToken();
      if (token == null) throw Exception('Sessão expirada. Por favor, faça login novamente.');
      final client = auth.authService.client;

      final planData = await client.action('platformSubscription:getMyPlan', {'token': token}, true);
      final currentPlan = planData != null ? ((planData as Map)['planName'] ?? 'gratuito').toString() : 'gratuito';

      final res = await client.action('platformAddon:activateStore', {'token': token}, true);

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
              initialSelectedPlanId: 'store-addon',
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
    return BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
      child: Container(
        height: MediaQuery.of(context).size.height * 0.85,
        decoration: BoxDecoration(
          color: const Color(0xFF04140E).withValues(alpha: 0.96),
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(32),
            topRight: Radius.circular(32),
          ),
          border: Border.all(color: _green.withValues(alpha: 0.3), width: 1.5),
          boxShadow: [
            BoxShadow(
              color: _green.withValues(alpha: 0.18),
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
                top: -40,
                right: -30,
                child: Container(
                  width: 180,
                  height: 180,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(color: _green.withValues(alpha: 0.2), blurRadius: 60, spreadRadius: 20),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Colors.white24,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    Text(
                      'ATIVAR LOJA ONLINE',
                      style: GoogleFonts.outfit(
                        color: _mint,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.4,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Venda produtos do CT direto no app dos alunos',
                      style: GoogleFonts.outfit(
                        color: Colors.white,
                        fontSize: 26,
                        fontWeight: FontWeight.w900,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Catálogo, estoque, pedidos e PIX automático — sem planilha e sem sair do FitFlow.',
                      style: GoogleFonts.roboto(color: Colors.white60, fontSize: 14, height: 1.45),
                    ),
                    const SizedBox(height: 28),
                    _bullet('Catálogo no app do aluno'),
                    _bullet('Controle de estoque em tempo real'),
                    _bullet('Checkout com PIX e venda assistida'),
                    _bullet('Pedidos centralizados na recepção'),
                    const Spacer(),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Valor mensal', style: GoogleFonts.roboto(color: Colors.white38, fontSize: 11)),
                              Text(
                                'R\$ 29,90',
                                style: GoogleFonts.outfit(
                                  color: Colors.white,
                                  fontSize: 28,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ],
                          ),
                        ),
                        ElevatedButton(
                          onPressed: _loading ? null : _activateAddon,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _green,
                            foregroundColor: const Color(0xFF04140E),
                            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          ),
                          child: _loading
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF04140E)),
                                )
                              : Text(
                                  'Gerar PIX',
                                  style: GoogleFonts.outfit(fontWeight: FontWeight.w700, fontSize: 15),
                                ),
                        ),
                      ],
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

  Widget _bullet(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Icon(Icons.check_circle, color: _mint, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: GoogleFonts.roboto(color: Colors.white70, fontSize: 14),
            ),
          ),
        ],
      ),
    );
  }
}
