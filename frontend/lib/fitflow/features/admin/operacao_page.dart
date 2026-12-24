import 'dart:ui';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/widgets/animated_background.dart';
import '../../../core/widgets/touch_scale_effect.dart';
import '../../core/auth/auth_provider.dart';
import '../../core/auth/admin_access.dart';
import 'package:flow_os/core/screens/screen_access.dart';

class _OperacaoModuleItem {
  final String title;
  final String subtitle;
  final String eyebrow;
  final String route;
  final String moduleId;
  final Color glowColor;
  final String coverPath;

  const _OperacaoModuleItem({
    required this.title,
    required this.subtitle,
    required this.eyebrow,
    required this.route,
    required this.moduleId,
    required this.glowColor,
    required this.coverPath,
  });
}

class OperacaoPage extends ConsumerStatefulWidget {
  const OperacaoPage({super.key});

  @override
  ConsumerState<OperacaoPage> createState() => _OperacaoPageState();
}

class _OperacaoPageState extends ConsumerState<OperacaoPage> {
  void _openModule(_OperacaoModuleItem mod) {
    context.push(mod.route);
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authNotifierProvider).currentUser;
    final mediaQuery = MediaQuery.of(context);
    final screenWidth = mediaQuery.size.width;

    double padding = 20.0;
    if (screenWidth >= 900) {
      padding = 40.0;
    } else if (screenWidth >= 600) {
      padding = 30.0;
    }

    final bool isWeb = screenWidth >= 900;
    final int crossAxisCount = isWeb ? 2 : 1;
    final double cardHeight = isWeb ? 210.0 : 150.0;

    final double gridWidth = screenWidth - (padding * 2);
    final double totalSpacing = (crossAxisCount - 1) * 16.0;
    final double cellWidth = (gridWidth - totalSpacing) / crossAxisCount;
    final double childAspectRatio = cellWidth / cardHeight;

    // Módulos operacionais do Fitflow
    final List<_OperacaoModuleItem> allModules = [
      const _OperacaoModuleItem(
        title: 'Atendimento WhatsApp',
        subtitle: 'Central de conversas, CRM em tempo real, notas internas e áudios com transcrição',
        eyebrow: 'MENSAGENS & CRM',
        route: '/admin/painel/operacao/atendimento',
        moduleId: 'operacao',
        glowColor: Color(0xFF22C55E),
        coverPath: 'assets/capas/fitflow_whatsapp.png',
      ),
      const _OperacaoModuleItem(
        title: 'Pipeline de Vendas',
        subtitle: 'Funil de matrículas, gestão de leads, agendamento de experimentais e taxa de conversão',
        eyebrow: 'CRM & CONVERSÃO',
        route: '/admin/painel/operacao/pipeline',
        moduleId: 'operacao',
        glowColor: Color(0xFF3B82F6),
        coverPath: 'assets/capas/fitflow_dashboard.png',
      ),
      const _OperacaoModuleItem(
        title: 'Contatos & Audiência',
        subtitle: 'Base inteligente de alunos, leads de WhatsApp, histórico e segmentação',
        eyebrow: 'RELACIONAMENTO & BASE',
        route: '/admin/painel/operacao/contatos',
        moduleId: 'operacao',
        glowColor: Color(0xFF06B6D4),
        coverPath: 'assets/capas/membros e alunos.png',
      ),
      const _OperacaoModuleItem(
        title: 'Agenda Operacional',
        subtitle: 'Grade diária de treinos, escala de tatames e alunos em aula experimental',
        eyebrow: 'HORÁRIOS & EXPERIMENTAIS',
        route: '/admin/painel/operacao/agenda',
        moduleId: 'operacao',
        glowColor: Color(0xFFF59E0B),
        coverPath: 'assets/capas/Turmas e Horários.png',
      ),
      const _OperacaoModuleItem(
        title: 'Configurações da Operação',
        subtitle: 'Centralize conexões WhatsApp, automações do bot, regras do funil e tatames',
        eyebrow: 'CENTRAL DE AJUSTES',
        route: '/admin/painel/operacao/configuracoes',
        moduleId: 'operacao',
        glowColor: Color(0xFF10B981),
        coverPath: 'assets/capas/configuração.png',
      ),
      const _OperacaoModuleItem(
        title: 'Automação WhatsApp',
        subtitle: 'Disparos automáticos de lembretes, boas-vindas, faltas e avisos de renovação',
        eyebrow: 'DISPAROS INTELIGENTES',
        route: '/admin/academia/automacao-whatsapp',
        moduleId: 'whatsapp',
        glowColor: Color(0xFF8B5CF6),
        coverPath: 'assets/capas/automacao.png',
      ),
      const _OperacaoModuleItem(
        title: 'Conexão & QR Code',
        subtitle: 'Status da instância, pareamento via QR Code e diagnóstico da conexão',
        eyebrow: 'INTEGRAÇÃO & SESSÃO',
        route: '/admin/configuracoes/integracoes/vzaps',
        moduleId: 'integrations',
        glowColor: Color(0xFF06B6D4),
        coverPath: 'assets/capas/integrações.png',
      ),
    ];

    final modules = allModules
        .where((m) => canAccessAdminModule(user, m.moduleId) && ref.watch(screenGateProvider)(m.route))
        .toList();

    return Scaffold(
      backgroundColor: const Color(0xFF070709),
      body: AnimatedBackground(
        child: RefreshIndicator(
          color: const Color(0xFF22C55E),
          backgroundColor: const Color(0xFF16161C),
          strokeWidth: 2.5,
          onRefresh: () async {
            setState(() {});
          },
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
            slivers: [
              // Header de Operação com botão de voltar
              SliverToBoxAdapter(
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(padding, 16.0, padding, 8.0),
                    child: Row(
                      children: [
                        TouchScaleEffect(
                          onTap: () {
                            if (context.canPop()) {
                              context.pop();
                            } else {
                              context.go('/admin/painel');
                            }
                          },
                          child: Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: const Color(0xFF16161C).withValues(alpha: 0.8),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.08),
                              ),
                            ),
                            child: const Icon(
                              Icons.arrow_back_ios_new_rounded,
                              color: Colors.white,
                              size: 18,
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'OPERAÇÕES DA UNIDADE',
                                style: GoogleFonts.inter(
                                  color: const Color(0xFF22C55E),
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 1.5,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Operação',
                                style: GoogleFonts.outfit(
                                  color: Colors.white,
                                  fontSize: 26,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: -0.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: const Color(0xFF22C55E).withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: const Color(0xFF22C55E).withValues(alpha: 0.25),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                CupertinoIcons.chat_bubble_2_fill,
                                size: 14,
                                color: Color(0xFF22C55E),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'WHATSAPP & CRM',
                                style: GoogleFonts.inter(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFF22C55E),
                                  letterSpacing: 0.5,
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

              // Espaçador do Header
              const SliverToBoxAdapter(
                child: SizedBox(height: 16),
              ),

              // Grid de Módulos da Operação
              SliverPadding(
                padding: EdgeInsets.fromLTRB(
                  padding,
                  8.0,
                  padding,
                  MediaQuery.of(context).padding.bottom + 24.0,
                ),
                sliver: SliverGrid(
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: crossAxisCount,
                    crossAxisSpacing: 16.0,
                    mainAxisSpacing: 16.0,
                    childAspectRatio: childAspectRatio,
                  ),
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final mod = modules[index];
                      final accentColor = mod.glowColor;
                      return TouchScaleEffect(
                        onTap: () => _openModule(mod),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(24),
                          child: BackdropFilter(
                            filter: ImageFilter.blur(sigmaX: 12.0, sigmaY: 12.0),
                            child: Container(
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
                                        widthFactor: 0.7,
                                        child: ShaderMask(
                                          shaderCallback: (rect) {
                                            return LinearGradient(
                                              begin: Alignment.centerRight,
                                              end: Alignment.centerLeft,
                                              colors: [
                                                Colors.black.withValues(alpha: 0.55),
                                                Colors.transparent,
                                              ],
                                            ).createShader(rect);
                                          },
                                          blendMode: BlendMode.dstIn,
                                          child: Image.asset(
                                            mod.coverPath,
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
                                        onTap: () => _openModule(mod),
                                        borderRadius: BorderRadius.circular(24),
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(horizontal: 22.0, vertical: 20.0),
                                          child: Row(
                                            children: [
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                  mainAxisAlignment: MainAxisAlignment.center,
                                                  children: [
                                                    Text(
                                                      mod.eyebrow,
                                                      style: GoogleFonts.inter(
                                                        color: accentColor,
                                                        fontSize: 9.5,
                                                        fontWeight: FontWeight.w800,
                                                        letterSpacing: 1.5,
                                                      ),
                                                    ),
                                                    const SizedBox(height: 8),
                                                    Text(
                                                      mod.title,
                                                      maxLines: 1,
                                                      overflow: TextOverflow.ellipsis,
                                                      style: GoogleFonts.outfit(
                                                        color: Colors.white,
                                                        fontSize: isWeb ? 18.0 : 16.0,
                                                        fontWeight: FontWeight.bold,
                                                        letterSpacing: -0.3,
                                                      ),
                                                    ),
                                                    const SizedBox(height: 6),
                                                    Text(
                                                      mod.subtitle,
                                                      maxLines: 2,
                                                      overflow: TextOverflow.ellipsis,
                                                      style: GoogleFonts.inter(
                                                        color: Colors.white.withValues(alpha: 0.65),
                                                        fontSize: isWeb ? 12.0 : 11.0,
                                                        height: 1.35,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              const SizedBox(width: 12),
                                              Container(
                                                width: 36,
                                                height: 36,
                                                decoration: BoxDecoration(
                                                  shape: BoxShape.circle,
                                                  color: Colors.white.withValues(alpha: 0.05),
                                                  border: Border.all(
                                                    color: Colors.white.withValues(alpha: 0.1),
                                                  ),
                                                ),
                                                child: const Icon(
                                                  Icons.arrow_forward_ios_rounded,
                                                  color: Colors.white,
                                                  size: 14,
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
                    },
                    childCount: modules.length,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
