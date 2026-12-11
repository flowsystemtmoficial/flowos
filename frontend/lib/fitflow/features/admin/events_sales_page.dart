import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'widgets/event_addon_upgrade_sheet.dart';

class EventsSalesPage extends StatefulWidget {
  const EventsSalesPage({super.key});

  static Future<bool?> show(BuildContext context) {
    return Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (context) => const EventsSalesPage()),
    );
  }

  @override
  State<EventsSalesPage> createState() => _EventsSalesPageState();
}

class _EventsSalesPageState extends State<EventsSalesPage> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0D0614), // Fundo ultra escuro arroxeado
      body: Stack(
        children: [
          // Efeitos de luz de fundo (Glows neon roxos sutil)
          Positioned(
            top: -100,
            right: -50,
            child: Container(
              width: 300,
              height: 300,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF9333EA).withValues(alpha: 0.15),
                    blurRadius: 80,
                    spreadRadius: 40,
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            bottom: 200,
            left: -100,
            child: Container(
              width: 350,
              height: 350,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFFC084FC).withValues(alpha: 0.12),
                    blurRadius: 100,
                    spreadRadius: 50,
                  ),
                ],
              ),
            ),
          ),

          // Conteúdo rolável
          SafeArea(
            child: CustomScrollView(
              physics: const BouncingScrollPhysics(),
              slivers: [
                // Top Header customizado
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white70, size: 20),
                          onPressed: () => Navigator.pop(context),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: const Color(0xFF9333EA).withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: const Color(0xFF9333EA).withValues(alpha: 0.4), width: 1),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.workspace_premium, color: Color(0xFFC084FC), size: 16),
                              const SizedBox(width: 6),
                              Text(
                                'ADICIONAL PREMIUM',
                                style: GoogleFonts.outfit(
                                  color: const Color(0xFFE9D5FF),
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1.2,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Hero Section
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.all(24.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Badge pequeno
                        Text(
                          'MÓDULO DE EVENTOS & GRADUAÇÕES',
                          style: GoogleFonts.outfit(
                            color: const Color(0xFFC084FC),
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.5,
                          ),
                        ),
                        const SizedBox(height: 12),
                        // Título com gradiente usando ShaderMask
                        ShaderMask(
                          shaderCallback: (bounds) => const LinearGradient(
                            colors: [Colors.white, Color(0xFFC084FC), Color(0xFF9333EA)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ).createShader(bounds),
                          child: Text(
                            'Organize Eventos e Exames de Faixa Digitais',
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
                          'Chega de planilhas e papéis acumulados. Controle graduações, venda convites, emita certificados automáticos e gerencie tudo diretamente pelo app da sua academia.',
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
                        border: Border.all(color: const Color(0xFF9333EA).withValues(alpha: 0.35), width: 1.5),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF9333EA).withValues(alpha: 0.2),
                            blurRadius: 25,
                            spreadRadius: -5,
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(22),
                        child: Image.asset(
                          'assets/capas/fga_events_cover.jpg',
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) => Container(
                            color: const Color(0xFF1E1B4B),
                            child: const Center(
                              child: Icon(Icons.emoji_events, color: Color(0xFFC084FC), size: 48),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),

                // Lista de Funcionalidades (Grid/Lista de Cards Premium)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'O que está incluso:',
                          style: GoogleFonts.outfit(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 16),
                        _buildFeatureCard(
                          icon: Icons.military_tech,
                          title: 'Exames de Faixa & Graduações',
                          description: 'Gerencie o progresso dos alunos, valide a presença mínima, defina avaliadores e registre trocas de faixa automaticamente.',
                          color: const Color(0xFF9333EA),
                        ),
                        const SizedBox(height: 16),
                        _buildFeatureCard(
                          icon: Icons.confirmation_number,
                          title: 'Venda de Ingressos & Inscrições',
                          description: 'Configure seminários, torneios internos ou festivais. Alunos compram ingressos e inscrições pelo celular e você recebe direto via PIX.',
                          color: const Color(0xFFC084FC),
                        ),
                        const SizedBox(height: 16),
                        _buildFeatureCard(
                          icon: Icons.card_membership,
                          title: 'Certificados Digitais com QR Code',
                          description: 'Emita e envie certificados profissionais automaticamente para os alunos aprovados, com assinatura e validação por QR Code.',
                          color: const Color(0xFFE9D5FF),
                        ),
                        const SizedBox(height: 16),
                        _buildFeatureCard(
                          icon: Icons.notifications_active,
                          title: 'Notificações & Cronogramas',
                          description: 'Mantenha os alunos engajados enviando notificações push sobre cronogramas, horários de chaves de lutas e resultados em tempo real.',
                          color: const Color(0xFFA855F7),
                        ),
                      ],
                    ),
                  ),
                ),

                // Depoimentos / Prova Social
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 40.0, bottom: 20.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 24.0),
                          child: Text(
                            'Histórias de Sucesso',
                            style: GoogleFonts.outfit(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          physics: const BouncingScrollPhysics(),
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Row(
                            children: [
                              _buildTestimonialCard(
                                name: 'Mestre Carlos Silva',
                                role: 'Dono da Gracie Barra Centro',
                                quote: 'No primeiro exame de faixa usando o FitFlow economizei mais de 10 horas de trabalho manual e vendi 80 convites direto pelo app!',
                                avatarColor: Colors.purple,
                              ),
                              const SizedBox(width: 12),
                              _buildTestimonialCard(
                                name: 'Professora Amanda Lima',
                                role: 'Fundadora da CT Arena Judô',
                                quote: 'Os alunos adoraram os certificados automáticos com QR Code. Deu um ar muito mais profissional aos nossos exames sem nenhum custo extra.',
                                avatarColor: Colors.deepPurple,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // FAQ Section
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.all(24.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Perguntas Frequentes',
                          style: GoogleFonts.outfit(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Material(
                          color: Colors.white.withValues(alpha: 0.02),
                          borderRadius: BorderRadius.circular(16),
                          child: Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
                            ),
                            child: Theme(
                              data: Theme.of(context).copyWith(
                                dividerColor: Colors.transparent,
                              ),
                              child: Column(
                              children: [
                                _buildFaqTile(
                                  question: 'Como funciona a cobrança?',
                                  answer: 'É uma assinatura mensal adicional recorrente de R\$ 39,90. Você pode ativar e cancelar a qualquer momento sem fidelidade ou taxas extras de rescisão.',
                                ),
                                Divider(color: Colors.white.withValues(alpha: 0.05), height: 1),
                                _buildFaqTile(
                                  question: 'Preciso pagar taxas sobre os ingressos?',
                                  answer: 'Não! Diferente de outras plataformas de eventos, o FitFlow não cobra taxa de comissão por ingresso vendido. Todo o valor cai 100% direto na sua conta cadastrada.',
                                ),
                                Divider(color: Colors.white.withValues(alpha: 0.05), height: 1),
                                _buildFaqTile(
                                  question: 'Como os alunos acessam os certificados?',
                                  answer: 'Após você homologar a aprovação do exame de faixa, os alunos recebem uma notificação push e o certificado fica disponível para download em PDF diretamente na área do aluno no aplicativo.',
                                ),
                              ],
                            ),
                          ),
                        ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Espaço extra para não cobrir pelo CTA fixo
                const SliverToBoxAdapter(
                  child: SizedBox(height: 110),
                ),
              ],
            ),
          ),

          // Botão flutuante CTA de rodapé com design deslumbrante
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: ClipRRect(
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0D0614).withValues(alpha: 0.85),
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
                              'Valor mensal',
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
                                  'R\$ 39,90',
                                  style: GoogleFonts.outfit(
                                    color: Colors.white,
                                    fontSize: 22,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                                Text(
                                  '/mês',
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
                      // Botão Roxo Brilhante
                      ElevatedButton(
                        onPressed: () async {
                          final navigator = Navigator.of(context);
                          // Abre o bottom sheet de ativação/upgrade que gera o Pix
                          final activated = await EventAddonUpgradeSheet.show(context);
                          if (activated == true) {
                            navigator.pop(true); // Retorna true para a página anterior atualizar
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
                          backgroundColor: WidgetStateProperty.all(const Color(0xFF9333EA)),
                          overlayColor: WidgetStateProperty.all(Colors.white.withValues(alpha: 0.1)),
                        ),
                        child: Container(
                          decoration: BoxDecoration(
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF9333EA).withValues(alpha: 0.5),
                                blurRadius: 15,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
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
          const Icon(Icons.format_quote, color: Color(0xFFC084FC), size: 28),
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
      iconColor: const Color(0xFFC084FC),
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
