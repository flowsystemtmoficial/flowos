import 'dart:ui';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/theme/flow_background.dart';
import '../../../core/widgets/flow_app_bar_title.dart';
import 'agenda_os_plans_provider.dart';

class AgendaOsPlansScreen extends ConsumerWidget {
  const AgendaOsPlansScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activePlan = ref.watch(agendaOsPlanProvider);
    final pricing = ref.watch(agendaOsPricingProvider);
    final basicPrice = pricing['basic'] ?? 39.90;
    final premiumPrice = pricing['premium'] ?? 79.90;
    final double screenWidth = MediaQuery.of(context).size.width;
    final bool isWide = screenWidth >= 700;

    return Scaffold(
      backgroundColor: Colors.transparent, // Permite que o FlowBackground seja visível
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const FlowAppBarTitle(
          title: 'Planos de Assinatura',
          icon: Icons.card_membership_rounded,
          gradientColors: [Color(0xFFA855F7), Color(0xFF6B21A8)], // Roxo/Lilás Agenda OS
        ),
      ),
      body: FlowBackground(
        child: SafeArea(
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // Título de destaque
                Text(
                  'Escolha o plano ideal para o seu negócio',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.inter(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Gerencie horários, membros, finanças e decole sua produtividade.',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    color: Colors.white.withValues(alpha: 0.6),
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 32),

                // Layout de Planos (Linha ou Coluna baseado na largura da tela)
                isWide
                    ? Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: _buildPlanCard(
                              context: context,
                              ref: ref,
                              plan: AgendaOsPlan.appointmentsOnly,
                              title: 'Plano Básico',
                              price: 'R\$ ${basicPrice.toStringAsFixed(2).replaceAll('.', ',')}',
                              period: '/mês',
                              subtitle: 'Foco exclusivo em agendamentos rápidos.',
                              isActive: activePlan == AgendaOsPlan.appointmentsOnly,
                              glowColor: const Color(0xFF3B82F6), // Azul Elétrico
                              features: [
                                _FeatureRow(text: 'Controle de Horários & Calendário', isAllowed: true),
                                _FeatureRow(text: 'Agendamentos Ilimitados', isAllowed: true),
                                _FeatureRow(text: 'Gestão de Clientes', isAllowed: true),
                                _FeatureRow(text: 'Cadastro de Membros/Barbeiros', isAllowed: false),
                                _FeatureRow(text: 'Catálogo de Serviços', isAllowed: false),
                                _FeatureRow(text: 'Controle Financeiro e Caixas', isAllowed: false),
                                _FeatureRow(text: 'Métricas e Gráficos de Faturamento', isAllowed: false),
                              ],
                            ),
                          ),
                          const SizedBox(width: 20),
                          Expanded(
                            child: _buildPlanCard(
                              context: context,
                              ref: ref,
                              plan: AgendaOsPlan.allAccess,
                              title: 'Plano Premium',
                              price: 'R\$ ${premiumPrice.toStringAsFixed(2).replaceAll('.', ',')}',
                              period: '/mês',
                              subtitle: 'Controle total da sua barbearia ou negócio.',
                              isActive: activePlan == AgendaOsPlan.allAccess,
                              isRecommended: true,
                              glowColor: const Color(0xFFA855F7), // Roxo Neon
                              features: [
                                _FeatureRow(text: 'Controle de Horários & Calendário', isAllowed: true),
                                _FeatureRow(text: 'Agendamentos Ilimitados', isAllowed: true),
                                _FeatureRow(text: 'Gestão de Clientes', isAllowed: true),
                                _FeatureRow(text: 'Cadastro de Membros/Barbeiros', isAllowed: true),
                                _FeatureRow(text: 'Catálogo de Serviços', isAllowed: true),
                                _FeatureRow(text: 'Controle Financeiro e Caixas', isAllowed: true),
                                _FeatureRow(text: 'Métricas e Gráficos de Faturamento', isAllowed: true),
                              ],
                            ),
                          ),
                        ],
                      )
                    : Column(
                        children: [
                          _buildPlanCard(
                            context: context,
                            ref: ref,
                            plan: AgendaOsPlan.appointmentsOnly,
                            title: 'Plano Básico',
                            price: 'R\$ ${basicPrice.toStringAsFixed(2).replaceAll('.', ',')}',
                            period: '/mês',
                            subtitle: 'Foco exclusivo em agendamentos rápidos.',
                            isActive: activePlan == AgendaOsPlan.appointmentsOnly,
                            glowColor: const Color(0xFF3B82F6),
                            features: [
                              _FeatureRow(text: 'Controle de Horários & Calendário', isAllowed: true),
                              _FeatureRow(text: 'Agendamentos Ilimitados', isAllowed: true),
                              _FeatureRow(text: 'Gestão de Clientes', isAllowed: true),
                              _FeatureRow(text: 'Cadastro de Membros/Barbeiros', isAllowed: false),
                              _FeatureRow(text: 'Catálogo de Serviços', isAllowed: false),
                              _FeatureRow(text: 'Controle Financeiro e Caixas', isAllowed: false),
                              _FeatureRow(text: 'Métricas e Gráficos de Faturamento', isAllowed: false),
                            ],
                          ),
                          const SizedBox(height: 24),
                          _buildPlanCard(
                            context: context,
                            ref: ref,
                            plan: AgendaOsPlan.allAccess,
                            title: 'Plano Premium',
                            price: 'R\$ ${premiumPrice.toStringAsFixed(2).replaceAll('.', ',')}',
                            period: '/mês',
                            subtitle: 'Controle total da sua barbearia ou negócio.',
                            isActive: activePlan == AgendaOsPlan.allAccess,
                            isRecommended: true,
                            glowColor: const Color(0xFFA855F7),
                            features: [
                              _FeatureRow(text: 'Controle de Horários & Calendário', isAllowed: true),
                              _FeatureRow(text: 'Agendamentos Ilimitados', isAllowed: true),
                              _FeatureRow(text: 'Gestão de Clientes', isAllowed: true),
                              _FeatureRow(text: 'Cadastro de Membros/Barbeiros', isAllowed: true),
                              _FeatureRow(text: 'Catálogo de Serviços', isAllowed: true),
                              _FeatureRow(text: 'Controle Financeiro e Caixas', isAllowed: true),
                              _FeatureRow(text: 'Métricas e Gráficos de Faturamento', isAllowed: true),
                            ],
                          ),
                        ],
                      ),
                
                const SizedBox(height: 40),
                // Footer legal sutil
                Text(
                  'Cancelamento fácil a qualquer momento. Sujeito aos termos de uso.',
                  style: GoogleFonts.inter(
                    color: Colors.white.withValues(alpha: 0.35),
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPlanCard({
    required BuildContext context,
    required WidgetRef ref,
    required AgendaOsPlan plan,
    required String title,
    required String price,
    required String period,
    required String subtitle,
    required bool isActive,
    required Color glowColor,
    required List<_FeatureRow> features,
    bool isRecommended = false,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF16161C).withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: isActive 
              ? glowColor 
              : isRecommended 
                  ? glowColor.withValues(alpha: 0.4) 
                  : Colors.white.withValues(alpha: 0.06),
          width: isActive ? 2.0 : 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: isActive 
                ? glowColor.withValues(alpha: 0.15) 
                : Colors.black.withValues(alpha: 0.3),
            blurRadius: isActive ? 20 : 15,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: Stack(
            children: [
              // Badge de Recomendado
              if (isRecommended)
                Positioned(
                  top: 0,
                  right: 0,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    decoration: BoxDecoration(
                      color: glowColor,
                      borderRadius: const BorderRadius.only(
                        bottomLeft: Radius.circular(16),
                      ),
                    ),
                    child: Text(
                      'RECOMENDADO',
                      style: GoogleFonts.inter(
                        color: Colors.white,
                        fontSize: 9,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.0,
                      ),
                    ),
                  ),
                ),

              Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 8),
                    // Título do plano
                    Text(
                      title,
                      style: GoogleFonts.inter(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),
                    // Preço
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(
                          price,
                          style: GoogleFonts.inter(
                            color: Colors.white,
                            fontSize: 32,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          period,
                          style: GoogleFonts.inter(
                            color: Colors.white.withValues(alpha: 0.5),
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    // Descrição
                    Text(
                      subtitle,
                      style: GoogleFonts.inter(
                        color: Colors.white.withValues(alpha: 0.55),
                        fontSize: 12,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 24),
                    const Divider(color: Colors.white12, height: 1),
                    const SizedBox(height: 24),

                    // Lista de recursos
                    ...features.map((f) => Padding(
                          padding: const EdgeInsets.only(bottom: 12.0),
                          child: Row(
                            children: [
                              Icon(
                                f.isAllowed
                                    ? CupertinoIcons.checkmark_alt_circle_fill
                                    : CupertinoIcons.xmark_circle_fill,
                                color: f.isAllowed
                                    ? const Color(0xFF10B981) // Verde
                                    : Colors.white.withValues(alpha: 0.2),
                                size: 18,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  f.text,
                                  style: GoogleFonts.inter(
                                    color: f.isAllowed
                                        ? Colors.white.withValues(alpha: 0.85)
                                        : Colors.white.withValues(alpha: 0.35),
                                    fontSize: 12.5,
                                    fontWeight: f.isAllowed ? FontWeight.w500 : FontWeight.normal,
                                    decoration: f.isAllowed ? null : TextDecoration.lineThrough,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        )),

                    const SizedBox(height: 24),
                    // Botão de ativação
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: isActive 
                              ? Colors.white.withValues(alpha: 0.08) 
                              : glowColor,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                            side: isActive 
                                ? BorderSide(color: Colors.white.withValues(alpha: 0.15)) 
                                : BorderSide.none,
                          ),
                        ),
                        onPressed: isActive
                            ? null
                            : () async {
                                await ref.read(agendaOsPlanProvider.notifier).setPlan(plan);
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      backgroundColor: Colors.transparent,
                                      elevation: 0,
                                      content: Container(
                                        padding: const EdgeInsets.all(16),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF16161C).withValues(alpha: 0.9),
                                          borderRadius: BorderRadius.circular(16),
                                          border: Border.all(color: glowColor.withValues(alpha: 0.4), width: 1),
                                          boxShadow: [
                                            BoxShadow(
                                              color: glowColor.withValues(alpha: 0.1),
                                              blurRadius: 12,
                                              offset: const Offset(0, 4),
                                            ),
                                          ],
                                        ),
                                        child: Row(
                                          children: [
                                            Icon(Icons.check_circle_rounded, color: glowColor),
                                            const SizedBox(width: 12),
                                            Expanded(
                                              child: Text(
                                                'Plano alterado para $title com sucesso!',
                                                style: GoogleFonts.inter(
                                                  color: Colors.white,
                                                  fontWeight: FontWeight.w600,
                                                  fontSize: 13,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  );
                                }
                              },
                        child: Text(
                          isActive ? 'Plano Ativo' : 'Selecionar Plano',
                          style: GoogleFonts.inter(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: isActive ? Colors.white70 : Colors.white,
                          ),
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
    );
  }
}

class _FeatureRow {
  final String text;
  final bool isAllowed;

  _FeatureRow({required this.text, required this.isAllowed});
}
