import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/widgets/flow_header.dart';
import '../../../core/theme/flow_background.dart';
import '../../../core/config/app_config.dart';



// ──────────────────────────────────────────────
// Modelo de FAQ
// ──────────────────────────────────────────────
class _FaqItem {
  final String question;
  final String answer;

  const _FaqItem({required this.question, required this.answer});
}

// ──────────────────────────────────────────────
// Modelo de Atendente
// ──────────────────────────────────────────────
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
      question: 'O que são áreas seguras (cerca eletrônica)?',
      answer:
          'Em breve você poderá configurar áreas seguras no mapa para receber alertas quando o veículo entrar ou sair de uma região. Acesse Mapa → Áreas Seguras para criar cercas personalizadas. Enquanto isso, use os alertas de ignição e velocidade no painel principal.',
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

  static const _agendaOsFaqItems = [
    _FaqItem(
      question: 'Como configurar meus horários de atendimento?',
      answer:
          'Acesse Configurações → Horário de Func. Lá você pode definir os dias de funcionamento da barbearia, o horário de abertura e fechamento, além do intervalo de almoço e expediente para cada dia de forma independente.',
    ),
    _FaqItem(
      question: 'Como associar comissões aos meus barbeiros/membros?',
      answer:
          'No menu Configurações, acesse a tela "Comissões" (disponível no Plano Completo). Você poderá definir a porcentagem de comissão padrão para cada membro da equipe sobre os serviços realizados.',
    ),
    _FaqItem(
      question: 'Como bloquear horários específicos na agenda?',
      answer:
          'Na tela da agenda, toque no botão "+" ou clique em um horário livre e selecione a opção de criar um bloqueio ou ausência temporária (como almoço ou folga). Isso impedirá agendamentos de clientes nesse período.',
    ),
    _FaqItem(
      question: 'Como os meus clientes realizam agendamentos online?',
      answer:
          'Cada estabelecimento possui um link único de agendamento online. Você pode copiar este link na tela inicial ou no perfil do estabelecimento e compartilhá-lo no Instagram ou WhatsApp para que os clientes agendem de forma autônoma.',
    ),
    _FaqItem(
      question: 'Posso usar o aplicativo offline?',
      answer:
          'O Agenda OS necessita de conexão com a internet (Wi-Fi ou dados móveis) para salvar e sincronizar os agendamentos em tempo real na nuvem, garantindo que toda a sua equipe veja a agenda atualizada instantaneamente.',
    ),
    _FaqItem(
      question: 'Como gerenciar a base de clientes e ver o histórico?',
      answer:
          'Acesse o menu de Membros → Clientes. Lá você verá a lista de contatos cadastrados, histórico de atendimentos passados, faturamento total gerado por cliente e informações de fidelidade.',
    ),
  ];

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



  // ──────────────────────────────────────────────
  // BUILD
  // ──────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final flavor = ref.watch(appConfigProvider).flavor;
    final isBarber = flavor == Flavor.barber;
    final primaryColor = isBarber ? const Color(0xFF8B5CF6) : const Color(0xFF00E5FF);
    final faqItems = isBarber ? _agendaOsFaqItems : _faqItems;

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
                      _buildSectionLabel('NOSSOS ATENDENTES'),
                      const SizedBox(height: 14),
                      _buildAttendants(),

                      const SizedBox(height: 36),
                      _buildSectionLabel('PERGUNTAS FREQUENTES'),
                      const SizedBox(height: 14),
                      _buildFaq(primaryColor, faqItems),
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


  // ──────────────────────────────────────────────
  // ATENDENTES
  // ──────────────────────────────────────────────
  Widget _buildAttendants() {
    return Column(
      children: _attendants.map((a) => _buildAttendantCard(a)).toList(),
    );
  }

  Widget _buildAttendantCard(_Attendant attendant) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF0B0C10).withValues(alpha: 0.75),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.08),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // Foto circular com borda brilhante gradiente
                Container(
                  width: 64,
                  height: 64,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      colors: [Color(0xFF00E5FF), Color(0xFFEC4899)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                  ),
                  padding: const EdgeInsets.all(2),
                  child: ClipOval(
                    child: Image.asset(
                      attendant.photo,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) => Container(
                        color: Colors.white10,
                        child: const Icon(
                          Icons.person_rounded,
                          color: Colors.white54,
                          size: 32,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                // Informações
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
                      Row(
                        children: [
                          const Icon(
                            Icons.access_time_rounded,
                            color: Colors.white38,
                            size: 13,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            attendant.hours,
                            style: GoogleFonts.inter(
                              color: Colors.white.withValues(alpha: 0.45),
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          _buildContactButton(
                            label: 'WhatsApp',
                            icon: Icons.chat_bubble_rounded,
                            color: const Color(0xFF25D366),
                            onTap: () => _launchWhatsApp(attendant.whatsapp),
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
      ),
    );
  }

  Widget _buildContactButton({
    required String label,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(30),
        splashColor: color.withValues(alpha: 0.15),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(30),
            border: Border.all(
              color: color.withValues(alpha: 0.25),
              width: 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: color, size: 13),
              const SizedBox(width: 4),
              Text(
                label,
                style: GoogleFonts.inter(
                  color: color,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _launchWhatsApp(String phone) async {
    final uri = Uri.parse(
      'https://wa.me/${phone.replaceAll(RegExp(r'[^0-9]'), '')}',
    );
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Não foi possível abrir o WhatsApp para: $phone'),
            backgroundColor: Colors.red.withValues(alpha: 0.8),
          ),
        );
      }
    }
  }




  // ──────────────────────────────────────────────
  // FAQ
  // ──────────────────────────────────────────────
  Widget _buildFaq(Color primaryColor, List<_FaqItem> faqItems) {
    return Column(
      children: List.generate(faqItems.length, (i) {
        final item = faqItems[i];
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
