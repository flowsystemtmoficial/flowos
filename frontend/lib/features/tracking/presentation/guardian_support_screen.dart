import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/widgets/flow_header.dart';
import '../../../core/theme/flow_background.dart';

// ──────────────────────────────────────────────
// Modelo de canal de atendimento
// ──────────────────────────────────────────────
class _SupportChannel {
  final String label;
  final String description;
  final IconData icon;
  final Color color;
  final String value;
  final String scheme; // 'whatsapp' | 'email' | 'phone'

  const _SupportChannel({
    required this.label,
    required this.description,
    required this.icon,
    required this.color,
    required this.value,
    required this.scheme,
  });
}

// ──────────────────────────────────────────────
// Modelo de FAQ
// ──────────────────────────────────────────────
class _FaqItem {
  final String question;
  final String answer;

  const _FaqItem({required this.question, required this.answer});
}

// ──────────────────────────────────────────────
// Modelo de status de serviço
// ──────────────────────────────────────────────
class _ServiceStatus {
  final String name;
  final bool operational;
  final IconData icon;

  const _ServiceStatus({
    required this.name,
    required this.operational,
    required this.icon,
  });
}

// ──────────────────────────────────────────────
// Tela principal
// ──────────────────────────────────────────────
class GuardianSupportScreen extends ConsumerStatefulWidget {
  const GuardianSupportScreen({super.key});

  @override
  ConsumerState<GuardianSupportScreen> createState() =>
      _GuardianSupportScreenState();
}

class _GuardianSupportScreenState
    extends ConsumerState<GuardianSupportScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  int? _expandedFaqIndex;

  // ── Dados de suporte ──────────────────────────
  static const _channels = [
    _SupportChannel(
      label: 'WhatsApp',
      description: 'Resposta em até 15 minutos',
      icon: Icons.chat_bubble_rounded,
      color: Color(0xFF25D366),
      value: '+5511999999999',
      scheme: 'whatsapp',
    ),
    _SupportChannel(
      label: 'E-mail',
      description: 'suporte@sentinelagps.com.br',
      icon: Icons.email_rounded,
      color: Color(0xFF00B4FF),
      value: 'suporte@sentinelagps.com.br',
      scheme: 'email',
    ),
    _SupportChannel(
      label: 'Telefone',
      description: 'Seg–Sex, 8h às 18h',
      icon: Icons.phone_rounded,
      color: Color(0xFFEC4899),
      value: '+5511999999999',
      scheme: 'phone',
    ),
  ];

  static const _faqItems = [
    _FaqItem(
      question: 'Como ativar o rastreamento do meu veículo?',
      answer:
          'Acesse a tela "Meu Mapa" e toque no ícone de localização. Certifique-se de que o rastreador está instalado corretamente e com sinal de dados ativo (4G/2G). Caso o veículo não apareça, aguarde até 2 minutos para a primeira sincronização.',
    ),
    _FaqItem(
      question: 'O que é o bloqueio remoto e como funciona?',
      answer:
          'O bloqueio remoto interrompe o circuito de ignição do veículo via GPRS. Acesse "Comandos" → "Bloquear Motor". O bloqueio é confirmado em tempo real e o veículo não poderá dar partida até ser desbloqueado. Atenção: nunca bloqueie um veículo em movimento.',
    ),
    _FaqItem(
      question: 'Por quanto tempo fica armazenado o histórico de rotas?',
      answer:
          'No plano atual, o histórico completo de rotas é armazenado por 30 dias. Você pode exportar relatórios em PDF na tela de Histórico a qualquer momento dentro desse período.',
    ),
    _FaqItem(
      question: 'Recebi um alerta de cerca eletrônica. O que faço?',
      answer:
          'O alerta de geofence indica que o veículo entrou ou saiu de uma área configurada. Acesse o Mapa para verificar a posição atual. Se for uma movimentação não autorizada, use o comando de bloqueio e entre em contato com nossa equipe.',
    ),
    _FaqItem(
      question: 'Como adicionar um novo veículo à minha conta?',
      answer:
          'Acesse Configurações → Meus Veículos → "Adicionar Veículo". Você precisará do número IMEI do rastreador instalado no veículo. Em caso de dúvidas na instalação, contate nossa equipe técnica via WhatsApp.',
    ),
    _FaqItem(
      question: 'O rastreador aparece offline. O que pode ser?',
      answer:
          'As causas mais comuns são: (1) Área sem cobertura de dados, (2) rastreador sem energia (verifique a fiação), (3) SIM card bloqueado por inadimplência da operadora. Aguarde 5 minutos e verifique novamente. Se persistir, contate o suporte.',
    ),
  ];

  static const _services = [
    _ServiceStatus(
      name: 'Rastreamento GPS',
      operational: true,
      icon: Icons.gps_fixed_rounded,
    ),
    _ServiceStatus(
      name: 'API de Comandos',
      operational: true,
      icon: Icons.send_rounded,
    ),
    _ServiceStatus(
      name: 'Notificações Push',
      operational: true,
      icon: Icons.notifications_active_rounded,
    ),
    _ServiceStatus(
      name: 'Histórico de Rotas',
      operational: true,
      icon: Icons.route_rounded,
    ),
  ];

  // ──────────────────────────────────────────────
  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat(reverse: true);
    _pulseAnimation = Tween<double>(begin: 0.85, end: 1.0).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  // ── Lança URLs externas ────────────────────────
  Future<void> _launchChannel(_SupportChannel ch) async {
    Uri uri;
    switch (ch.scheme) {
      case 'whatsapp':
        uri = Uri.parse(
          'https://wa.me/${ch.value.replaceAll(RegExp(r'[^0-9]'), '')}',
        );
      case 'email':
        uri = Uri(
          scheme: 'mailto',
          path: ch.value,
          queryParameters: {'subject': 'Suporte Sentinela GPS'},
        );
      case 'phone':
        uri = Uri(scheme: 'tel', path: ch.value);
      default:
        return;
    }
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Não foi possível abrir: ${ch.value}'),
            backgroundColor: Colors.red.withValues(alpha: 0.8),
          ),
        );
      }
    }
  }

  // ──────────────────────────────────────────────
  // BUILD
  // ──────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final primaryColor = const Color(0xFF00E5FF);

    return FlowBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        extendBodyBehindAppBar: true,
        appBar: FlowHeader(
          title: 'Suporte',
          icon: Icons.headset_mic_rounded,
          automaticallyImplyLeading: true,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
            onPressed: () => context.pop(),
          ),
        ),
        body: CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 24, 20, 8),
                  child: Column(
                    children: [
                      _buildHero(primaryColor),
                      const SizedBox(height: 36),
                      _buildSectionLabel('CANAIS DE ATENDIMENTO'),
                      const SizedBox(height: 14),
                      _buildChannels(),
                      const SizedBox(height: 36),
                      _buildSectionLabel('STATUS DOS SERVIÇOS'),
                      const SizedBox(height: 14),
                      _buildServiceStatus(),
                      const SizedBox(height: 36),
                      _buildSectionLabel('PERGUNTAS FREQUENTES'),
                      const SizedBox(height: 14),
                      _buildFaq(primaryColor),
                      const SizedBox(height: 60),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ──────────────────────────────────────────────
  // HERO
  // ──────────────────────────────────────────────
  Widget _buildHero(Color primaryColor) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 24),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                primaryColor.withValues(alpha: 0.08),
                const Color(0xFFEC4899).withValues(alpha: 0.05),
                const Color(0xFF0B0C10).withValues(alpha: 0.6),
              ],
            ),
            borderRadius: BorderRadius.circular(28),
            border: Border.all(
              color: primaryColor.withValues(alpha: 0.15),
              width: 1,
            ),
          ),
          child: Column(
            children: [
              // Ícone com pulso
              ScaleTransition(
                scale: _pulseAnimation,
                child: Container(
                  width: 80,
                  height: 80,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        primaryColor.withValues(alpha: 0.25),
                        primaryColor.withValues(alpha: 0.05),
                      ],
                    ),
                    border: Border.all(
                      color: primaryColor.withValues(alpha: 0.4),
                      width: 1.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: primaryColor.withValues(alpha: 0.2),
                        blurRadius: 24,
                        spreadRadius: 4,
                      ),
                    ],
                  ),
                  child: Icon(
                    Icons.headset_mic_rounded,
                    color: primaryColor,
                    size: 38,
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'Como podemos ajudar?',
                style: GoogleFonts.inter(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Nossa equipe técnica está disponível\npara resolver qualquer problema com seu rastreador.',
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(
                  color: Colors.white.withValues(alpha: 0.55),
                  fontSize: 13.5,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 20),
              // Badge de SLA
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.green.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(50),
                  border: Border.all(color: Colors.green.withValues(alpha: 0.3)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.green,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Atendimento Online — Resp. em até 15 min',
                      style: GoogleFonts.inter(
                        color: Colors.green,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.3,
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

  // ──────────────────────────────────────────────
  // LABEL DE SEÇÃO
  // ──────────────────────────────────────────────
  Widget _buildSectionLabel(String label) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Text(
        label,
        style: GoogleFonts.inter(
          color: Colors.white30,
          fontSize: 10,
          fontWeight: FontWeight.w900,
          letterSpacing: 2.5,
        ),
      ),
    );
  }

  // ──────────────────────────────────────────────
  // CANAIS
  // ──────────────────────────────────────────────
  Widget _buildChannels() {
    return Column(
      children: _channels.map((ch) => _buildChannelCard(ch)).toList(),
    );
  }

  Widget _buildChannelCard(_SupportChannel ch) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () => _launchChannel(ch),
              splashColor: ch.color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(20),
              child: Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: const Color(0xFF0B0C10).withValues(alpha: 0.75),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: ch.color.withValues(alpha: 0.18),
                    width: 1,
                  ),
                ),
                child: Row(
                  children: [
                    // Ícone
                    Container(
                      width: 50,
                      height: 50,
                      decoration: BoxDecoration(
                        color: ch.color.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: ch.color.withValues(alpha: 0.2),
                          width: 1,
                        ),
                      ),
                      child: Icon(ch.icon, color: ch.color, size: 24),
                    ),
                    const SizedBox(width: 16),
                    // Textos
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            ch.label,
                            style: GoogleFonts.inter(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            ch.description,
                            style: GoogleFonts.inter(
                              color: Colors.white.withValues(alpha: 0.45),
                              fontSize: 12.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Seta
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: ch.color.withValues(alpha: 0.08),
                      ),
                      child: Icon(
                        Icons.arrow_forward_ios_rounded,
                        color: ch.color,
                        size: 14,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ──────────────────────────────────────────────
  // STATUS DOS SERVIÇOS
  // ──────────────────────────────────────────────
  Widget _buildServiceStatus() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: const Color(0xFF0B0C10).withValues(alpha: 0.75),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.08),
            ),
          ),
          child: Column(
            children: [
              // Header com status geral
              Row(
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.green,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.green.withValues(alpha: 0.5),
                          blurRadius: 8,
                          spreadRadius: 1,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    'Todos os sistemas operacionais',
                    style: GoogleFonts.inter(
                      color: Colors.green,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    'Atualizado agora',
                    style: GoogleFonts.inter(
                      color: Colors.white24,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const Divider(color: Colors.white10, height: 1),
              const SizedBox(height: 16),
              // Lista de serviços
              ..._services.map((s) => _buildServiceRow(s)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildServiceRow(_ServiceStatus s) {
    final color = s.operational ? Colors.green : Colors.red;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Icon(s.icon, color: Colors.white38, size: 18),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              s.name,
              style: GoogleFonts.inter(
                color: Colors.white70,
                fontSize: 13.5,
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(50),
              border: Border.all(color: color.withValues(alpha: 0.3)),
            ),
            child: Text(
              s.operational ? 'Operacional' : 'Instável',
              style: GoogleFonts.inter(
                color: color,
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ──────────────────────────────────────────────
  // FAQ
  // ──────────────────────────────────────────────
  Widget _buildFaq(Color primaryColor) {
    return Column(
      children: List.generate(_faqItems.length, (i) {
        final item = _faqItems[i];
        final isExpanded = _expandedFaqIndex == i;
        return _buildFaqItem(item, i, isExpanded, primaryColor);
      }),
    );
  }

  Widget _buildFaqItem(
    _FaqItem item,
    int index,
    bool isExpanded,
    Color primaryColor,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeInOut,
            decoration: BoxDecoration(
              color: isExpanded
                  ? primaryColor.withValues(alpha: 0.07)
                  : const Color(0xFF0B0C10).withValues(alpha: 0.75),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: isExpanded
                    ? primaryColor.withValues(alpha: 0.25)
                    : Colors.white.withValues(alpha: 0.07),
                width: 1,
              ),
            ),
            child: Column(
              children: [
                // Pergunta — tappable
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() {
                        _expandedFaqIndex = isExpanded ? null : index;
                      });
                    },
                    borderRadius: BorderRadius.circular(18),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(18, 16, 14, 16),
                      child: Row(
                        children: [
                          Container(
                            width: 30,
                            height: 30,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: primaryColor.withValues(alpha: 0.12),
                            ),
                            child: Center(
                              child: Text(
                                '?',
                                style: GoogleFonts.inter(
                                  color: primaryColor,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Text(
                              item.question,
                              style: GoogleFonts.inter(
                                color: Colors.white,
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                height: 1.4,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          AnimatedRotation(
                            turns: isExpanded ? 0.5 : 0,
                            duration: const Duration(milliseconds: 250),
                            child: Icon(
                              Icons.keyboard_arrow_down_rounded,
                              color: isExpanded
                                  ? primaryColor
                                  : Colors.white38,
                              size: 22,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                // Resposta — animada
                AnimatedCrossFade(
                  firstChild: const SizedBox(width: double.infinity, height: 0),
                  secondChild: Padding(
                    padding: const EdgeInsets.fromLTRB(62, 0, 18, 18),
                    child: Text(
                      item.answer,
                      style: GoogleFonts.inter(
                        color: Colors.white.withValues(alpha: 0.6),
                        fontSize: 13.5,
                        height: 1.6,
                      ),
                    ),
                  ),
                  crossFadeState: isExpanded
                      ? CrossFadeState.showSecond
                      : CrossFadeState.showFirst,
                  duration: const Duration(milliseconds: 250),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
