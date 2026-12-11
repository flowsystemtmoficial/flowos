import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:share_plus/share_plus.dart';

import 'package:flow_os/core/auth/auth_provider.dart';
import 'package:flow_os/core/auth/business_localization.dart';
import 'package:flow_os/core/widgets/flow_header.dart';
import 'package:flow_os/core/theme/flow_background.dart';
import '../../dashboard/presentation/agenda_os_plans_provider.dart';

class BookingSiteScreen extends ConsumerWidget {
  const BookingSiteScreen({super.key});

  Future<void> _launchUrl(BuildContext context, String urlString) async {
    final uri = Uri.parse(urlString);
    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Não foi possível abrir o link no navegador.'),
              backgroundColor: Colors.redAccent,
            ),
          );
        }
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Erro ao tentar abrir o navegador.'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  void _shareUrl(String urlString, String businessName) {
    Share.share(
      'Faça seu agendamento online no $businessName! Acesse nosso portal exclusivo: $urlString',
      subject: 'Agendamento Online — $businessName',
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loc = ref.watch(businessLocalizationProvider);
    final activePlan = ref.watch(agendaOsPlanProvider);
    final userContextAsync = ref.watch(userContextProvider);
    
    final isTattoo = loc.isTattoo;
    final primaryColor = isTattoo ? const Color(0xFFFF5722) : const Color(0xFF00F0FF); // Laranja Neon vs Ciano
    
    final userContext = userContextAsync.value;
    final organization = userContext?['organization'] as Map<String, dynamic>?;
    final slug = organization?['slug'] as String? ?? '';
    final businessName = organization?['name'] as String? ?? (isTattoo ? 'Estúdio de Tatuagem' : 'Barbearia VIP');
    
    // URL de agendamento do cliente
    final String bookingUrl = slug.isNotEmpty 
        ? 'https://flowos.app/$slug' 
        : 'https://flowos.app/seunegocio';
        
    final isPremium = activePlan == AgendaOsPlan.allAccess;

    return FlowBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: FlowHeader(
          title: "Site de Agendamento",
          icon: Icons.public_rounded,
          automaticallyImplyLeading: true,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
            onPressed: () => context.pop(),
          ),
        ),
        body: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Padding(
            padding: const EdgeInsets.all(20.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Card de status da página (Glassmorphic)
                ClipRRect(
                  borderRadius: BorderRadius.circular(24),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 10.0, sigmaY: 10.0),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(22.0),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0e0f14).withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.08),
                          width: 1.0,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                "STATUS DO PORTAL",
                                style: GoogleFonts.inter(
                                  color: Colors.white.withValues(alpha: 0.5),
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 1.5,
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: isPremium 
                                      ? Colors.greenAccent.withValues(alpha: 0.1) 
                                      : Colors.orangeAccent.withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(100),
                                  border: Border.all(
                                    color: isPremium ? Colors.greenAccent : Colors.orangeAccent,
                                    width: 1,
                                  ),
                                ),
                                child: Text(
                                  isPremium ? "ATIVO & ONLINE" : "AGUARDANDO UPGRADE",
                                  style: GoogleFonts.inter(
                                    color: isPremium ? Colors.greenAccent : Colors.orangeAccent,
                                    fontSize: 8.5,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 1.0,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          Text(
                            businessName,
                            style: GoogleFonts.oswald(
                              color: Colors.white,
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            isPremium 
                                ? "Seu site de agendamento online está público e recebendo reservas em tempo real."
                                : "Seu portal está inativo. Ative o plano Premium para permitir que clientes agendem pelo site público.",
                            style: GoogleFonts.inter(
                              color: Colors.white.withValues(alpha: 0.7),
                              fontSize: 12.5,
                              height: 1.4,
                            ),
                          ),
                          if (!isPremium) ...[
                            const SizedBox(height: 20),
                            InkWell(
                              onTap: () => context.push('/plans'),
                              borderRadius: BorderRadius.circular(14),
                              child: Container(
                                width: double.infinity,
                                padding: const EdgeInsets.symmetric(vertical: 14),
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: [
                                      primaryColor,
                                      primaryColor.withValues(alpha: 0.75),
                                    ],
                                  ),
                                  borderRadius: BorderRadius.circular(14),
                                  boxShadow: [
                                    BoxShadow(
                                      color: primaryColor.withValues(alpha: 0.3),
                                      blurRadius: 15,
                                      offset: const Offset(0, 5),
                                    ),
                                  ],
                                ),
                                child: Center(
                                  child: Text(
                                    "ATIVAR PLANO PREMIUM",
                                    style: GoogleFonts.inter(
                                      color: Colors.black,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 1.5,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
                
                const SizedBox(height: 24),
                
                // Seção da URL do Site
                Text(
                  "LINK DO PORTAL DO CLIENTE",
                  style: GoogleFonts.inter(
                    color: Colors.white.withValues(alpha: 0.5),
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.5,
                  ),
                ),
                const SizedBox(height: 12),
                
                ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 18.0, vertical: 16.0),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.03),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.05),
                        width: 1.0,
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.link_rounded, color: Colors.white60, size: 20),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            bookingUrl,
                            style: GoogleFonts.firaCode(
                              color: primaryColor,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          icon: const Icon(Icons.copy_rounded, color: Colors.white70, size: 20),
                          tooltip: 'Copiar Link',
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: bookingUrl));
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Row(
                                  children: [
                                    Icon(Icons.check_circle_rounded, color: primaryColor, size: 20),
                                    const SizedBox(width: 10),
                                    const Text('Link copiado para a área de transferência!'),
                                  ],
                                ),
                                backgroundColor: const Color(0xFF14151a),
                                duration: const Duration(seconds: 2),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ),
                
                const SizedBox(height: 16),
                
                // Botões de Ação Rápida
                Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        onTap: () => _launchUrl(context, bookingUrl),
                        borderRadius: BorderRadius.circular(16),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.04),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.06),
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.open_in_new_rounded, color: Colors.white, size: 16),
                              const SizedBox(width: 8),
                              Text(
                                "ABRIR SITE",
                                style: GoogleFonts.inter(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 1.0,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: InkWell(
                        onTap: () => _shareUrl(bookingUrl, businessName),
                        borderRadius: BorderRadius.circular(16),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.04),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.06),
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.share_rounded, color: Colors.white, size: 16),
                              const SizedBox(width: 8),
                              Text(
                                "COMPARTILHAR",
                                style: GoogleFonts.inter(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 1.0,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                
                const SizedBox(height: 32),
                
                // Caixa Informativa — Como usar
                Text(
                  "DICAS DE DIVULGAÇÃO",
                  style: GoogleFonts.inter(
                    color: Colors.white.withValues(alpha: 0.5),
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.5,
                  ),
                ),
                const SizedBox(height: 12),
                
                _buildTipItem(
                  icon: Icons.camera_alt_outlined,
                  title: "Biografia do Instagram",
                  description: "Coloque o link na biografia do perfil do seu estúdio/barbearia. Use uma chamada clara, como 'Reserve seu horário clicando no link abaixo!'.",
                ),
                _buildTipItem(
                  icon: Icons.chat_bubble_outline_rounded,
                  title: "Mensagem do WhatsApp Business",
                  description: "Configure uma resposta automática de ausência ou saudação no WhatsApp direcionando os clientes para o site de agendamento online.",
                ),
                _buildTipItem(
                  icon: Icons.place_outlined,
                  title: "Google Meu Negócio",
                  description: "Adicione a URL no campo 'Site' ou 'Link para agendamento' na sua ficha do Google para receber clientes diretamente da pesquisa e do Maps.",
                ),
                
                const SizedBox(height: 40),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTipItem({
    required IconData icon,
    required String title,
    required String description,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.03),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.05),
              ),
            ),
            child: Icon(icon, color: Colors.white70, size: 20),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GoogleFonts.inter(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  description,
                  style: GoogleFonts.inter(
                    color: Colors.white54,
                    fontSize: 12,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
