import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/auth/auth_provider.dart';
import 'plan_upgrade_bottom_sheet.dart';

class SiteSalesPage extends ConsumerStatefulWidget {
  final bool siteEnabled;
  const SiteSalesPage({super.key, this.siteEnabled = false});

  static Future<bool?> show(BuildContext context, {bool siteEnabled = false}) {
    return Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (context) => SiteSalesPage(siteEnabled: siteEnabled)),
    );
  }

  @override
  ConsumerState<SiteSalesPage> createState() => _SiteSalesPageState();
}

class _SiteSalesPageState extends ConsumerState<SiteSalesPage> {
  bool _loading = false;

  @override
  Widget build(BuildContext context) {
    const primaryColor = Color(0xFF0EA5E9); // Cyan / Sky Blue
    
    return Scaffold(
      backgroundColor: const Color(0xFF020617), // Fundo ultra escuro azulado
      body: Stack(
        children: [
          // Efeitos de luz de fundo (Glows neon azul sutil)
          Positioned(
            top: -100,
            right: -50,
            child: Container(
              width: 300,
              height: 300,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: primaryColor.withValues(alpha: 0.15),
              ),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 80, sigmaY: 80),
                child: Container(color: Colors.transparent),
              ),
            ),
          ),
          Positioned(
            bottom: 100,
            left: -100,
            child: Container(
              width: 350,
              height: 350,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF0284C7).withValues(alpha: 0.1),
              ),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 100, sigmaY: 100),
                child: Container(color: Colors.transparent),
              ),
            ),
          ),

          // Conteúdo da página
          CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: [
              // Custom App Bar com botão voltar
              SliverAppBar(
                leading: Container(
                  margin: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
                  ),
                  child: IconButton(
                    icon: const Icon(Icons.arrow_back, color: Colors.white, size: 20),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ),
                backgroundColor: Colors.transparent,
                elevation: 0,
                pinned: true,
                expandedHeight: 80,
                flexibleSpace: const FlexibleSpaceBar(
                  background: SizedBox.shrink(),
                ),
              ),

              // Hero Header Section
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Badge
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: primaryColor.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(100),
                          border: Border.all(color: primaryColor.withValues(alpha: 0.4), width: 1),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.language, color: primaryColor, size: 14),
                            const SizedBox(width: 6),
                            Text(
                              'SITE ADICIONAL',
                              style: GoogleFonts.outfit(
                                color: primaryColor,
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      // Título Principal com Gradiente
                      ShaderMask(
                        shaderCallback: (bounds) => const LinearGradient(
                          colors: [Colors.white, Color(0xFF38BDF8)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ).createShader(bounds),
                        child: Text(
                          'Sua Academia com Presença Digital Profissional',
                          style: GoogleFonts.outfit(
                            color: Colors.white,
                            fontSize: 32,
                            fontWeight: FontWeight.w900,
                            height: 1.2,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Tenha um site institucional moderno integrado ao FitFlow. Divulgue suas modalidades, exiba seus planos e capte matrículas online de forma totalmente automática.',
                        style: GoogleFonts.roboto(
                          color: Colors.white70,
                          fontSize: 15,
                          height: 1.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Imagem de Capa do Adicional (Visualização Premium)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24.0, 0.0, 24.0, 24.0),
                  child: Container(
                    height: 180,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: primaryColor.withValues(alpha: 0.35), width: 1.5),
                      boxShadow: [
                        BoxShadow(
                          color: primaryColor.withValues(alpha: 0.2),
                          blurRadius: 25,
                          spreadRadius: -5,
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(22),
                      child: Image.asset(
                        'assets/capas/fga_site_cover.jpg',
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) => Container(
                          color: const Color(0xFF0F172A),
                          child: const Center(
                            child: Icon(Icons.language, color: primaryColor, size: 48),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),

              // Lista de Funcionalidades
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Recursos do seu novo site:',
                        style: GoogleFonts.outfit(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 16),
                      _buildFeatureCard(
                        icon: Icons.dns_outlined,
                        title: 'Domínio Personalizado',
                        description: 'Aponte seu próprio domínio (ex: www.suaacademia.com.br) ou comece na hora com um subdomínio profissional gratuito da nossa plataforma.',
                        color: primaryColor,
                      ),
                      const SizedBox(height: 14),
                      _buildFeatureCard(
                        icon: Icons.shopping_bag_outlined,
                        title: 'Matrículas & Pagamentos Online',
                        description: 'Novos alunos podem escolher um plano e se matricular diretamente pelo site pagando por PIX, com liberação imediata no sistema FitFlow.',
                        color: primaryColor,
                      ),
                      const SizedBox(height: 14),
                      _buildFeatureCard(
                        icon: Icons.calendar_today_outlined,
                        title: 'Grade de Horários Integrada',
                        description: 'Exiba de forma automatizada e elegante os dias e horários de cada modalidade e treino da sua academia.',
                        color: primaryColor,
                      ),
                      const SizedBox(height: 14),
                      _buildFeatureCard(
                        icon: Icons.trending_up_outlined,
                        title: 'Otimizado para Vendas (SEO & Ads)',
                        description: 'Estrutura leve e de alta velocidade para indexar bem no Google. Pronto para configurar Pixel do Facebook e Google Analytics.',
                        color: primaryColor,
                      ),
                    ],
                  ),
                ),
              ),

              const SliverToBoxAdapter(child: SizedBox(height: 32)),

              // Depoimentos
              SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24.0),
                      child: Text(
                        'O que dizem os gestores:',
                        style: GoogleFonts.outfit(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      height: 165,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        physics: const BouncingScrollPhysics(),
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        children: [
                          _buildTestimonialCard(
                            name: 'Carlos Oliveira',
                            role: 'Proprietário da Iron Gym',
                            quote: 'Depois que ativamos o site, começamos a receber matrículas automáticas de madrugada. O Pix cai direto no Mercado Pago, recomendo muito!',
                            avatarColor: primaryColor,
                          ),
                          const SizedBox(width: 14),
                          _buildTestimonialCard(
                            name: 'Ana Beatriz',
                            role: 'Gestora do CT Fighter',
                            quote: 'Nossos alunos agora consultam a grade de horários direto no site. O visual é lindo e o domínio personalizado trouxe muito profissionalismo.',
                            avatarColor: Colors.tealAccent,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SliverToBoxAdapter(child: SizedBox(height: 32)),

              // FAQ
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20.0),
                  child: Material(
                    color: Colors.white.withValues(alpha: 0.01),
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
                      ),
                      child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.all(16.0),
                          child: Text(
                            'Perguntas Frequentes',
                            style: GoogleFonts.outfit(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        _buildFaqTile(
                          question: 'Como funciona a configuração do meu domínio?',
                          answer: 'Se você já possui um domínio registrado (ex: Registro.br), nossa equipe auxiliará no apontamento das configurações de DNS. Caso não possua, você ganha um link exclusivo da nossa plataforma gratuitamente (ex: suaacademia.fitflow.app).',
                        ),
                        _buildFaqTile(
                          question: 'Há taxas extras sobre as matrículas online?',
                          answer: 'Não. Todo o valor das matrículas e assinaturas vendidas através do seu site público vai 100% livre direto para a sua conta vinculada do Mercado Pago, sujeito apenas às tarifas de transação normais do próprio intermediador.',
                        ),
                        _buildFaqTile(
                          question: 'Posso alterar fotos e textos quando quiser?',
                          answer: 'Sim! Toda a gestão de conteúdo do site público (galeria de imagens, descrição, localização, horário de funcionamento e planos exibidos) é feita em tempo real e de forma simples pelo painel administrativo do seu aplicativo.',
                        ),
                      ],
                    ),
                  ),
                ),
                ),
              ),

              const SliverToBoxAdapter(child: SizedBox(height: 120)), // Espaço para não cobrir o rodapé
            ],
          ),

          // Rodapé Fixo de Compra / Status
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: ClipRect(
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
                child: Container(
                  padding: EdgeInsets.fromLTRB(24, 16, 24, 16 + MediaQuery.of(context).padding.bottom),
                  decoration: BoxDecoration(
                    color: const Color(0xFF020617).withValues(alpha: 0.85),
                    border: Border(
                      top: BorderSide(color: Colors.white.withValues(alpha: 0.08), width: 1),
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Valor de Ativação',
                              style: GoogleFonts.roboto(
                                color: Colors.white38,
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.baseline,
                              textBaseline: TextBaseline.alphabetic,
                              children: [
                                Text(
                                  'R\$ 300,00',
                                  style: GoogleFonts.outfit(
                                    color: Colors.white,
                                    fontSize: 22,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                                Text(
                                  ' / único',
                                  style: GoogleFonts.roboto(
                                    color: Colors.white54,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 16),
                      // Botão de Ação
                      widget.siteEnabled
                          ? Container(
                              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                              decoration: BoxDecoration(
                                color: Colors.greenAccent.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: Colors.greenAccent, width: 1.2),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.check_circle, color: Colors.greenAccent, size: 16),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Ativo',
                                    style: GoogleFonts.outfit(
                                      color: Colors.greenAccent,
                                      fontSize: 15,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                            )
                          : ElevatedButton(
                              onPressed: _loading ? null : () async {
                                final navigator = Navigator.of(context);
                                final scaffoldMessenger = ScaffoldMessenger.of(context);
                                
                                setState(() => _loading = true);
                                try {
                                  final auth = ref.read(authNotifierProvider.notifier);
                                  final token = await auth.authService.getToken();
                                  if (token == null) throw Exception('Sessão expirada.');
                                  final client = auth.authService.client;
                                  final res = await client.action('platformAddon:activateSite', {'token': token}, true);

                                  if (mounted) {
                                    setState(() => _loading = false);
                                    final map = res as Map?;
                                    if (map != null && map['success'] == true) {
                                      final subscriptionPaymentId = map['subscriptionPaymentId'] as String?;
                                      final pixData = {
                                        'mercadopagoQrCode': map['mercadopagoQrCode'],
                                        'mercadopagoQrCodeBase64': map['mercadopagoQrCodeBase64'],
                                        'amountCents': map['amountCents'],
                                      };
                                      
                                      final activated = await showModalBottomSheet<bool>(
                                        context: navigator.context,
                                        isScrollControlled: true,
                                        useSafeArea: true,
                                        backgroundColor: Colors.transparent,
                                        barrierColor: Colors.black54,
                                        shape: const RoundedRectangleBorder(
                                          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
                                        ),
                                        builder: (_) => PlanUpgradeBottomSheet(
                                          currentPlanName: 'gratuito',
                                          initialPixData: pixData,
                                          initialSubscriptionPaymentId: subscriptionPaymentId,
                                          initialSelectedPlanId: 'site-addon',
                                        ),
                                      );
                                      
                                      if (activated == true) {
                                        navigator.pop(true);
                                      }
                                    }
                                  }
                                } catch (e) {
                                  if (mounted) {
                                    setState(() => _loading = false);
                                    scaffoldMessenger.showSnackBar(
                                      SnackBar(
                                        content: Text('Erro ao iniciar ativação: $e'),
                                        backgroundColor: Colors.redAccent,
                                      ),
                                    );
                                  }
                                }
                              },
                              style: ElevatedButton.styleFrom(
                                foregroundColor: Colors.white,
                                backgroundColor: Colors.transparent,
                                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                elevation: 0,
                              ).copyWith(
                                backgroundColor: WidgetStateProperty.resolveWith((states) {
                                  if (states.contains(WidgetState.disabled)) {
                                    return Colors.white12;
                                  }
                                  return primaryColor;
                                }),
                                overlayColor: WidgetStateProperty.all(Colors.white.withValues(alpha: 0.1)),
                              ),
                              child: Container(
                                decoration: BoxDecoration(
                                  boxShadow: [
                                    BoxShadow(
                                      color: primaryColor.withValues(alpha: 0.5),
                                      blurRadius: 15,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    _loading
                                        ? const SizedBox(
                                            width: 16,
                                            height: 16,
                                            child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                                          )
                                        : Text(
                                            'Ativar ADICIONAL',
                                            style: GoogleFonts.outfit(
                                              fontSize: 15,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                    const SizedBox(width: 8),
                                    const Icon(Icons.arrow_forward, size: 16),
                                  ],
                                ),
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
    );
  }

  Widget _buildFeatureCard({
    required IconData icon,
    required String title,
    required String description,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.02),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.2), width: 1),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              shape: BoxShape.circle,
              border: Border.all(color: color.withValues(alpha: 0.3), width: 1),
            ),
            child: Icon(icon, color: color, size: 24),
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
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  description,
                  style: GoogleFonts.roboto(
                    color: Colors.white54,
                    fontSize: 13,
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

  Widget _buildTestimonialCard({
    required String name,
    required String role,
    required String quote,
    required Color avatarColor,
  }) {
    return Container(
      width: 280,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.02),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.format_quote, color: Color(0xFF38BDF8), size: 28),
          const SizedBox(height: 8),
          Text(
            quote,
            style: GoogleFonts.roboto(
              color: Colors.white70,
              fontSize: 13,
              fontStyle: FontStyle.italic,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              CircleAvatar(
                radius: 16,
                backgroundColor: avatarColor.withValues(alpha: 0.2),
                child: Text(
                  name.split(' ').last.substring(0, 1),
                  style: TextStyle(color: avatarColor, fontWeight: FontWeight.bold, fontSize: 12),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: GoogleFonts.outfit(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      role,
                      style: GoogleFonts.roboto(
                        color: Colors.white38,
                        fontSize: 11,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFaqTile({
    required String question,
    required String answer,
  }) {
    return ExpansionTile(
      title: Text(
        question,
        style: GoogleFonts.outfit(
          color: Colors.white,
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
      ),
      childrenPadding: const EdgeInsets.only(left: 16, right: 16, bottom: 16),
      iconColor: const Color(0xFF38BDF8),
      collapsedIconColor: Colors.white54,
      children: [
        Text(
          answer,
          style: GoogleFonts.roboto(
            color: Colors.white70,
            fontSize: 13,
            height: 1.4,
          ),
        ),
      ],
    );
  }
}
