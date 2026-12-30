import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/screens/screen_access.dart';
import '../../../core/widgets/flow_header.dart';
import 'grill_theme.dart';
import 'widgets/grill_page_scaffold.dart';
import 'widgets/grill_support_tickets.dart';

class _FaqItem {
  final String question;
  final String answer;
  /// Só aparece se a tela estiver ligada.
  final String? path;

  const _FaqItem({required this.question, required this.answer, this.path});
}

class _Attendant {
  final String name;
  final String photo;
  final String whatsapp;
  final String hours;

  const _Attendant({
    required this.name,
    required this.photo,
    required this.whatsapp,
    required this.hours,
  });
}

class GrillSupportScreen extends ConsumerStatefulWidget {
  const GrillSupportScreen({super.key});

  @override
  ConsumerState<GrillSupportScreen> createState() => _GrillSupportScreenState();
}

class _GrillSupportScreenState extends ConsumerState<GrillSupportScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;
  int? _expandedFaqIndex;

  static const _attendants = [
    _Attendant(
      name: 'Gabriel',
      photo: 'assets/suporte/gabriel.jpeg',
      whatsapp: '+55 88 9662-5261',
      hours: 'Seg–Sex, 8h às 18h',
    ),
    _Attendant(
      name: 'Assis',
      photo: 'assets/suporte/assis.jpeg',
      whatsapp: '+55 85 9256-1795',
      hours: 'Seg–Sex, 8h às 18h',
    ),
  ];

  static const _faqItems = [
    _FaqItem(
      question: 'Como abrir o turno de caixa?',
      answer:
          'Acesse Caixa → toque em "Abrir turno de caixa". '
          'As vendas só funcionam com o caixa aberto.',
    ),
    _FaqItem(
      question: 'Não consigo adicionar item ao cardápio pela biblioteca',
      answer:
          'Verifique sua conexão e tente novamente. Se o erro persistir, atualize o app '
          'e contate o suporte informando o nome do item e a categoria desejada.',
    ),
    _FaqItem(
      path: '/grillflow/balcao',
      question: 'Como registrar venda no balcão?',
      answer:
          'Abra Comanda Rápida (menu ou atalho em Caixa & Balcão). '
          'Selecione os itens, finalize o pagamento e confirme a venda.',
    ),
    _FaqItem(
      path: '/grillflow/delivery',
      question: 'Pedido de delivery não aparece na lista',
      answer:
          'Confirme se o caixa está aberto e se o pedido foi criado com itens válidos. '
          'Atualize a tela puxando para baixo. Se continuar, fale com nosso suporte.',
    ),
    _FaqItem(
      question: 'Como renovar minha assinatura?',
      answer:
          'Vá em Configurações → Planos e pague via PIX. Após a confirmação, '
          'o acesso é liberado automaticamente.',
    ),
    _FaqItem(
      question: 'Posso usar o GrillFlow em mais de um dispositivo?',
      answer:
          'Sim. Use a mesma conta de login em cada aparelho. Recomendamos apenas um '
          'operador por turno de caixa aberto para evitar conflitos no PDV.',
    ),
  ];

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat(reverse: true);
    _pulseAnimation = Tween<double>(begin: 0.88, end: 1.0).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  Future<void> _launchWhatsApp(String phone) async {
    final uri = Uri.parse(
      'https://wa.me/${phone.replaceAll(RegExp(r'[^0-9]'), '')}?text=${Uri.encodeComponent('Olá! Preciso de ajuda com o GrillFlow.')}',
    );
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Não foi possível abrir o WhatsApp para: $phone'),
          backgroundColor: Colors.red.withValues(alpha: 0.85),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final primary = grillPrimary(context);
    final secondary = grillSecondary(context);
    final allowed = ref.watch(screenGateProvider);
    final faq = [for (final item in _faqItems) if (item.path == null || allowed(item.path!)) item];

    return GrillPageScaffold(
      appBar: FlowHeader(
        title: 'Suporte',
        icon: Icons.headset_mic_rounded,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white70),
          onPressed: () => grillPopOrHome(context),
        ),
      ),
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 40),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildHero(primary, secondary),
                  const SizedBox(height: 32),
                  _sectionLabel('SEUS CHAMADOS'),
                  const SizedBox(height: 12),
                  const GrillSupportTickets(),
                  const SizedBox(height: 32),
                  _sectionLabel('NOSSOS ATENDENTES'),
                  const SizedBox(height: 12),
                  ..._attendants.map((a) => _attendantCard(a, primary, secondary)),
                  const SizedBox(height: 32),
                  _sectionLabel('PERGUNTAS FREQUENTES'),
                  const SizedBox(height: 12),
                  ...List.generate(faq.length, (i) {
                    return _faqTile(
                      faq[i],
                      i,
                      _expandedFaqIndex == i,
                      primary,
                    );
                  }),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionLabel(String label) {
    return Text(
      label,
      style: GoogleFonts.inter(
        color: Colors.white38,
        fontSize: 10,
        fontWeight: FontWeight.w800,
        letterSpacing: 1.6,
      ),
    );
  }

  Widget _buildHero(Color primary, Color secondary) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 24),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                primary.withValues(alpha: 0.28),
                secondary.withValues(alpha: 0.12),
                const Color(0xFF09090B),
              ],
            ),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: primary.withValues(alpha: 0.3)),
          ),
          child: Column(
            children: [
              ScaleTransition(
                scale: _pulseAnimation,
                child: Container(
                  width: 76,
                  height: 76,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(colors: [primary, secondary]),
                    boxShadow: [
                      BoxShadow(
                        color: primary.withValues(alpha: 0.35),
                        blurRadius: 24,
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                  child: const Icon(Icons.local_fire_department_rounded, color: Colors.white, size: 36),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'Suporte GrillFlow',
                style: GoogleFonts.inter(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Estamos aqui para ajudar com caixa, cardápio,\nmesas e assinatura.',
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(
                  color: Colors.white60,
                  fontSize: 13.5,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFF10B981).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.35)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: const BoxDecoration(color: Color(0xFF10B981), shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Atendimento online — resposta em até 15 min',
                      style: GoogleFonts.inter(
                        color: const Color(0xFF10B981),
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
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

  Widget _attendantCard(_Attendant attendant, Color primary, Color secondary) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF16161C).withValues(alpha: 0.85),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: primary.withValues(alpha: 0.15)),
            ),
            child: Row(
              children: [
                Container(
                  width: 60,
                  height: 60,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(colors: [primary, secondary]),
                  ),
                  padding: const EdgeInsets.all(2),
                  child: ClipOval(
                    child: Image.asset(
                      attendant.photo,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const Icon(Icons.person, color: Colors.white54),
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        attendant.name,
                        style: GoogleFonts.inter(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        attendant.hours,
                        style: GoogleFonts.inter(color: Colors.white54, fontSize: 12),
                      ),
                      const SizedBox(height: 10),
                      InkWell(
                        onTap: () => _launchWhatsApp(attendant.whatsapp),
                        borderRadius: BorderRadius.circular(24),
                        child: Ink(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                          decoration: BoxDecoration(
                            color: const Color(0xFF25D366).withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(color: const Color(0xFF25D366).withValues(alpha: 0.35)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.chat_bubble_rounded, color: Color(0xFF25D366), size: 14),
                              const SizedBox(width: 6),
                              Text(
                                'WhatsApp',
                                style: GoogleFonts.inter(
                                  color: const Color(0xFF25D366),
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _faqTile(_FaqItem item, int index, bool isExpanded, Color primary) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            decoration: BoxDecoration(
              color: isExpanded
                  ? primary.withValues(alpha: 0.08)
                  : const Color(0xFF16161C).withValues(alpha: 0.8),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isExpanded ? primary.withValues(alpha: 0.28) : Colors.white.withValues(alpha: 0.08),
              ),
            ),
            child: Column(
              children: [
                InkWell(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    setState(() => _expandedFaqIndex = isExpanded ? null : index);
                  },
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
                    child: Row(
                      children: [
                        Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            color: primary.withValues(alpha: 0.15),
                            shape: BoxShape.circle,
                          ),
                          child: Center(
                            child: Text(
                              '?',
                              style: GoogleFonts.inter(
                                color: primary,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            item.question,
                            style: GoogleFonts.inter(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              height: 1.35,
                            ),
                          ),
                        ),
                        Icon(
                          isExpanded ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                          color: isExpanded ? primary : Colors.white38,
                        ),
                      ],
                    ),
                  ),
                ),
                if (isExpanded)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(56, 0, 16, 16),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        item.answer,
                        style: GoogleFonts.inter(
                          color: Colors.white60,
                          fontSize: 13,
                          height: 1.55,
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
