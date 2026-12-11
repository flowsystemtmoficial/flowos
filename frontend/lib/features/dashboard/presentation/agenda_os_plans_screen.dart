import 'dart:async';
import 'dart:convert';
import 'dart:ui';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/theme/flow_background.dart';
import '../../../core/widgets/flow_app_bar_title.dart';
import '../../../core/network/convex_client.dart';
import 'agenda_os_plans_provider.dart';

// ─── Constantes ───────────────────────────────────────────────────────────────

const _kPurple = Color(0xFFA855F7);
const _kPurpleDark = Color(0xFF6B21A8);
const _kBlue = Color(0xFF3B82F6);
const _kGreen = Color(0xFF10B981);
const _kBg = Color(0xFF16161C);

// ─── Tela Principal ───────────────────────────────────────────────────────────

class AgendaOsPlansScreen extends ConsumerStatefulWidget {
  const AgendaOsPlansScreen({super.key});

  @override
  ConsumerState<AgendaOsPlansScreen> createState() =>
      _AgendaOsPlansScreenState();
}

class _AgendaOsPlansScreenState extends ConsumerState<AgendaOsPlansScreen> {
  bool _isProcessing = false;

  String _formatCurrency(double v) =>
      'R\$ ${v.toStringAsFixed(2).replaceAll('.', ',')}';

  String _formatDate(int? ms) {
    if (ms == null) return '—';
    final d = DateTime.fromMillisecondsSinceEpoch(ms);
    return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
  }

  /// Gera cobrança PIX via backend e abre modal
  Future<void> _handleSelectPlan(String plan, double amount) async {
    if (_isProcessing) return;
    setState(() => _isProcessing = true);
    try {
      final convex = ref.read(convexClientProvider);
      final raw = await convex.mutation('barber_billing:createPayment', {
        'plan': plan,
      });
      if (raw != null && mounted) {
        final invoice = Map<String, dynamic>.from(raw);
        await showDialog(
          context: context,
          barrierDismissible: false,
          builder: (_) => _BarberPixModal(
            invoice: invoice,
            planName: plan == 'premium' ? 'Plano Premium' : 'Plano Básico',
            planEnum: plan == 'premium'
                ? AgendaOsPlan.allAccess
                : AgendaOsPlan.appointmentsOnly,
          ),
        ).then((paid) {
          if (!mounted) return;
          if (paid == true) {
            // Atualiza estado local e invalida providers
            ref.read(agendaOsPlanProvider.notifier).setPlan(
                  plan == 'premium'
                      ? AgendaOsPlan.allAccess
                      : AgendaOsPlan.appointmentsOnly,
                );
            ref.invalidate(barberSubscriptionProvider);
            ref.invalidate(barberInvoicesProvider);
            ScaffoldMessenger.of(context).showSnackBar(
              _buildSuccessSnackBar(
                  plan == 'premium' ? 'Plano Premium' : 'Plano Básico'),
            );
          }
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Erro ao gerar PIX: $e'),
          backgroundColor: Colors.red.withValues(alpha: 0.8),
        ));
      }
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  SnackBar _buildSuccessSnackBar(String planName) {
    return SnackBar(
      backgroundColor: Colors.transparent,
      elevation: 0,
      content: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: _kBg.withValues(alpha: 0.95),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _kPurple.withValues(alpha: 0.4)),
          boxShadow: [
            BoxShadow(
              color: _kPurple.withValues(alpha: 0.15),
              blurRadius: 16,
              offset: const Offset(0, 4),
            )
          ],
        ),
        child: Row(
          children: [
            const Icon(Icons.check_circle_rounded, color: _kGreen),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                '🎉 $planName ativado com sucesso!',
                style: GoogleFonts.inter(
                    color: Colors.white, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final activePlan = ref.watch(agendaOsPlanProvider);
    final pricing = ref.watch(agendaOsPricingProvider);
    final basicPrice = pricing['basic'] ?? 39.90;
    final premiumPrice = pricing['premium'] ?? 79.90;
    final subscriptionAsync = ref.watch(barberSubscriptionProvider);
    final invoicesAsync = ref.watch(barberInvoicesProvider);
    final double screenWidth = MediaQuery.of(context).size.width;
    final bool isWide = screenWidth >= 700;

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon:
              const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const FlowAppBarTitle(
          title: 'Planos de Assinatura',
          icon: Icons.card_membership_rounded,
          gradientColors: [_kPurple, _kPurpleDark],
        ),
      ),
      body: FlowBackground(
        child: SafeArea(
          child: Stack(
            children: [
              // Glows de fundo
              Positioned(
                top: -100,
                right: -60,
                child: Container(
                  width: 260,
                  height: 260,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _kPurple.withValues(alpha: 0.07),
                  ),
                ),
              ),
              Positioned(
                bottom: -80,
                left: -40,
                child: Container(
                  width: 200,
                  height: 200,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _kBlue.withValues(alpha: 0.05),
                  ),
                ),
              ),

              SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    // Header de apresentação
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

                    const SizedBox(height: 24),

                    // ── Card de Status da Assinatura ──────────────────────
                    subscriptionAsync.when(
                      loading: () => const SizedBox.shrink(),
                      error: (e, st) => const SizedBox.shrink(),
                      data: (sub) => _buildSubscriptionStatusCard(sub),
                    ),

                    const SizedBox(height: 28),

                    // ── Cards de Planos ───────────────────────────────────
                    isWide
                        ? Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: _buildPlanCard(
                                  context: context,
                                  plan: AgendaOsPlan.appointmentsOnly,
                                  planKey: 'basic',
                                  title: 'Plano Básico',
                                  price: _formatCurrency(basicPrice),
                                  subtitle:
                                      'Foco exclusivo em agendamentos rápidos.',
                                  isActive:
                                      activePlan == AgendaOsPlan.appointmentsOnly,
                                  glowColor: _kBlue,
                                  amount: basicPrice,
                                  features: _basicFeatures,
                                ),
                              ),
                              const SizedBox(width: 20),
                              Expanded(
                                child: _buildPlanCard(
                                  context: context,
                                  plan: AgendaOsPlan.allAccess,
                                  planKey: 'premium',
                                  title: 'Plano Premium',
                                  price: _formatCurrency(premiumPrice),
                                  subtitle:
                                      'Controle total da sua barbearia ou negócio.',
                                  isActive:
                                      activePlan == AgendaOsPlan.allAccess,
                                  isRecommended: true,
                                  glowColor: _kPurple,
                                  amount: premiumPrice,
                                  features: _premiumFeatures,
                                ),
                              ),
                            ],
                          )
                        : Column(
                            children: [
                              _buildPlanCard(
                                context: context,
                                plan: AgendaOsPlan.appointmentsOnly,
                                planKey: 'basic',
                                title: 'Plano Básico',
                                price: _formatCurrency(basicPrice),
                                subtitle:
                                    'Foco exclusivo em agendamentos rápidos.',
                                isActive:
                                    activePlan == AgendaOsPlan.appointmentsOnly,
                                glowColor: _kBlue,
                                amount: basicPrice,
                                features: _basicFeatures,
                              ),
                              const SizedBox(height: 24),
                              _buildPlanCard(
                                context: context,
                                plan: AgendaOsPlan.allAccess,
                                planKey: 'premium',
                                title: 'Plano Premium',
                                price: _formatCurrency(premiumPrice),
                                subtitle:
                                    'Controle total da sua barbearia ou negócio.',
                                isActive:
                                    activePlan == AgendaOsPlan.allAccess,
                                isRecommended: true,
                                glowColor: _kPurple,
                                amount: premiumPrice,
                                features: _premiumFeatures,
                              ),
                            ],
                          ),

                    const SizedBox(height: 32),

                    // ── Faturas Pendentes ─────────────────────────────────
                    invoicesAsync.when(
                      loading: () => const SizedBox.shrink(),
                      error: (e, st) => const SizedBox.shrink(),
                      data: (invoices) {
                        final pending = invoices
                            .where((i) => i['status'] == 'pending')
                            .toList();
                        if (pending.isEmpty) return const SizedBox.shrink();
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _sectionLabel('FATURAS PENDENTES'),
                            const SizedBox(height: 12),
                            ...pending.map((inv) =>
                                _buildInvoiceItem(inv)),
                          ],
                        );
                      },
                    ),

                    const SizedBox(height: 32),

                    // Footer legal
                    Text(
                      'Cancelamento fácil a qualquer momento.\nPagamento seguro via PIX — Mercado Pago.',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.inter(
                        color: Colors.white.withValues(alpha: 0.30),
                        fontSize: 11,
                        height: 1.6,
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                ),
              ),

              // Loading overlay
              if (_isProcessing)
                Positioned.fill(
                  child: Container(
                    color: Colors.black.withValues(alpha: 0.5),
                    child: const Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          CircularProgressIndicator(color: _kPurple),
                          SizedBox(height: 16),
                          Text(
                            'Gerando QR Code PIX...',
                            style: TextStyle(color: Colors.white70),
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
    );
  }

  // ─── Card de Status da Assinatura ─────────────────────────────────────────
  Widget _buildSubscriptionStatusCard(Map<String, dynamic>? sub) {
    if (sub == null) return const SizedBox.shrink();

    final status = sub['status'] as String? ?? 'inactive';
    final isActive = status == 'active';
    final isBlocked = sub['isBlocked'] == true;
    final daysOverdue = (sub['daysOverdue'] as num?)?.toInt() ?? 0;
    final expiresAt = isActive
        ? _formatDate((sub['expiresAt'] as num?)?.toInt())
        : null;

    Color statusColor;
    String statusLabel;
    IconData statusIcon;

    if (isBlocked) {
      statusColor = Colors.red;
      statusLabel = 'BLOQUEADO';
      statusIcon = Icons.lock_rounded;
    } else if (isActive) {
      statusColor = _kGreen;
      statusLabel = 'ATIVO';
      statusIcon = Icons.verified_rounded;
    } else {
      statusColor = Colors.orange;
      statusLabel = 'PENDENTE';
      statusIcon = Icons.warning_amber_rounded;
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: _kBg.withValues(alpha: 0.7),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: statusColor.withValues(alpha: 0.25),
              width: 1.5,
            ),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(statusIcon, color: statusColor, size: 22),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          'Minha Assinatura',
                          style: GoogleFonts.inter(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: statusColor.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                                color: statusColor.withValues(alpha: 0.3)),
                          ),
                          child: Text(
                            statusLabel,
                            style: TextStyle(
                              color: statusColor,
                              fontSize: 9,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    if (isActive && expiresAt != null)
                      Text(
                        'Válido até $expiresAt',
                        style: GoogleFonts.inter(
                          color: _kGreen.withValues(alpha: 0.8),
                          fontSize: 12,
                        ),
                      )
                    else if (isBlocked)
                      Text(
                        '$daysOverdue dias de atraso — regularize para reativar',
                        style: GoogleFonts.inter(
                          color: Colors.red.withValues(alpha: 0.8),
                          fontSize: 12,
                        ),
                      )
                    else
                      Text(
                        'Selecione um plano abaixo para ativar via PIX',
                        style: GoogleFonts.inter(
                          color: Colors.white.withValues(alpha: 0.5),
                          fontSize: 12,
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

  // ─── Card de Plano ────────────────────────────────────────────────────────
  Widget _buildPlanCard({
    required BuildContext context,
    required AgendaOsPlan plan,
    required String planKey,
    required String title,
    required String price,
    required String subtitle,
    required bool isActive,
    required Color glowColor,
    required double amount,
    required List<_FeatureRow> features,
    bool isRecommended = false,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: _kBg.withValues(alpha: 0.85),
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
                ? glowColor.withValues(alpha: 0.18)
                : Colors.black.withValues(alpha: 0.25),
            blurRadius: isActive ? 24 : 15,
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
              // Badge RECOMENDADO
              if (isRecommended)
                Positioned(
                  top: 0,
                  right: 0,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 6),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [glowColor, glowColor.withValues(alpha: 0.7)],
                      ),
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

                    // Título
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
                          '/mês',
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
                    const SizedBox(height: 20),

                    // Features
                    ...features.map((f) => Padding(
                          padding: const EdgeInsets.only(bottom: 12.0),
                          child: Row(
                            children: [
                              Icon(
                                f.isAllowed
                                    ? CupertinoIcons.checkmark_alt_circle_fill
                                    : CupertinoIcons.xmark_circle_fill,
                                color: f.isAllowed
                                    ? _kGreen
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
                                    fontWeight: f.isAllowed
                                        ? FontWeight.w500
                                        : FontWeight.normal,
                                    decoration: f.isAllowed
                                        ? null
                                        : TextDecoration.lineThrough,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        )),

                    const SizedBox(height: 24),

                    // Botão
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: isActive
                              ? Colors.white.withValues(alpha: 0.06)
                              : glowColor,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                            side: isActive
                                ? BorderSide(
                                    color:
                                        Colors.white.withValues(alpha: 0.12))
                                : BorderSide.none,
                          ),
                        ),
                        onPressed: isActive || _isProcessing
                            ? null
                            : () => _handleSelectPlan(planKey, amount),
                        child: _isProcessing && !isActive
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2,
                                ),
                              )
                            : Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  if (!isActive) ...[
                                    const Icon(Icons.pix_rounded, size: 18),
                                    const SizedBox(width: 8),
                                  ],
                                  Text(
                                    isActive ? '✓ Plano Ativo' : 'Pagar via PIX',
                                    style: GoogleFonts.inter(
                                      fontSize: 14,
                                      fontWeight: FontWeight.bold,
                                      color: isActive
                                          ? Colors.white54
                                          : Colors.white,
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
    );
  }

  // ─── Fatura Pendente ─────────────────────────────────────────────────────
  Widget _buildInvoiceItem(Map<String, dynamic> inv) {
    final amount = (inv['amount'] as num?)?.toDouble() ?? 0.0;
    final dueDateMs = (inv['dueDate'] as num?)?.toInt() ??
        (inv['due_date'] as num?)?.toInt();
    final notes = inv['notes'] as String? ?? '';
    final plan = notes.contains('premium') ? 'Premium' : 'Básico';

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: InkWell(
            onTap: () async {
              setState(() => _isProcessing = true);
              try {
                final convex = ref.read(convexClientProvider);
                final raw = await convex.mutation(
                    'barber_billing:createPayment', {
                  'existingInvoiceId': inv['_id'] as String?,
                });
                if (raw != null && mounted) {
                  final updated = Map<String, dynamic>.from(raw);
                  await showDialog(
                    context: context,
                    barrierDismissible: false,
                    builder: (_) => _BarberPixModal(
                      invoice: updated,
                      planName: 'Plano $plan',
                      planEnum: plan == 'Premium'
                          ? AgendaOsPlan.allAccess
                          : AgendaOsPlan.appointmentsOnly,
                    ),
                  ).then((paid) {
                    if (paid == true && mounted) {
                      ref.invalidate(barberSubscriptionProvider);
                      ref.invalidate(barberInvoicesProvider);
                      ref.read(agendaOsPlanProvider.notifier).setPlan(
                            plan == 'Premium'
                                ? AgendaOsPlan.allAccess
                                : AgendaOsPlan.appointmentsOnly,
                          );
                    }
                  });
                }
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                    content: Text('Erro: $e'),
                    backgroundColor: Colors.red.withValues(alpha: 0.8),
                  ));
                }
              } finally {
                if (mounted) setState(() => _isProcessing = false);
              }
            },
            borderRadius: BorderRadius.circular(16),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: _kBg.withValues(alpha: 0.75),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                    color: _kPurple.withValues(alpha: 0.2), width: 1),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: _kPurple.withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.pix_rounded,
                        color: _kPurple, size: 20),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Plano $plan — Fatura Pendente',
                          style: GoogleFonts.inter(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          dueDateMs != null
                              ? 'Vencimento: ${_formatDate(dueDateMs)}'
                              : 'Toque para pagar via PIX',
                          style: GoogleFonts.inter(
                            color: Colors.white38,
                            fontSize: 11,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Toque para abrir o QR Code',
                          style: GoogleFonts.inter(
                            color: _kPurple.withValues(alpha: 0.7),
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    _formatCurrency(amount),
                    style: GoogleFonts.inter(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _sectionLabel(String label) {
    return Text(
      label,
      style: const TextStyle(
        color: Colors.white30,
        fontSize: 10,
        fontWeight: FontWeight.w900,
        letterSpacing: 2,
      ),
    );
  }
}

// ─── Listas de Features ───────────────────────────────────────────────────────

const _basicFeatures = [
  _FeatureRow(text: 'Controle de Horários & Calendário', isAllowed: true),
  _FeatureRow(text: 'Agendamentos Ilimitados', isAllowed: true),
  _FeatureRow(text: 'Gestão de Clientes', isAllowed: true),
  _FeatureRow(text: 'Cadastro de Membros/Barbeiros', isAllowed: false),
  _FeatureRow(text: 'Catálogo de Serviços', isAllowed: false),
  _FeatureRow(text: 'Controle Financeiro e Caixas', isAllowed: false),
  _FeatureRow(text: 'Métricas e Gráficos de Faturamento', isAllowed: false),
];

const _premiumFeatures = [
  _FeatureRow(text: 'Controle de Horários & Calendário', isAllowed: true),
  _FeatureRow(text: 'Agendamentos Ilimitados', isAllowed: true),
  _FeatureRow(text: 'Gestão de Clientes', isAllowed: true),
  _FeatureRow(text: 'Cadastro de Membros/Barbeiros', isAllowed: true),
  _FeatureRow(text: 'Catálogo de Serviços', isAllowed: true),
  _FeatureRow(text: 'Controle Financeiro e Caixas', isAllowed: true),
  _FeatureRow(text: 'Métricas e Gráficos de Faturamento', isAllowed: true),
];

class _FeatureRow {
  final String text;
  final bool isAllowed;
  const _FeatureRow({required this.text, required this.isAllowed});
}

// ─── Modal PIX BarberFlow ──────────────────────────────────────────────────────

class _BarberPixModal extends ConsumerStatefulWidget {
  final Map<String, dynamic> invoice;
  final String planName;
  final AgendaOsPlan planEnum;

  const _BarberPixModal({
    required this.invoice,
    required this.planName,
    required this.planEnum,
  });

  @override
  ConsumerState<_BarberPixModal> createState() => _BarberPixModalState();
}

class _BarberPixModalState extends ConsumerState<_BarberPixModal> {
  Timer? _pollingTimer;
  bool _isPaid = false;

  @override
  void initState() {
    super.initState();
    // Polling a cada 5s para detectar pagamento aprovado
    _pollingTimer = Timer.periodic(const Duration(seconds: 5), (_) async {
      try {
        final convex = ref.read(convexClientProvider);
        final raw = await convex.query('barber_billing:getInvoices', {});
        if (raw is List) {
          final matched = raw.firstWhere(
            (inv) => inv['_id'] == widget.invoice['_id'],
            orElse: () => null,
          );
          if (matched != null && matched['status'] == 'paid') {
            _pollingTimer?.cancel();
            if (mounted) setState(() => _isPaid = true);
            await Future.delayed(const Duration(seconds: 2));
            if (mounted) Navigator.of(context).pop(true);
          }
        }
      } catch (e) {
        debugPrint('[BarberPixModal] Polling erro: $e');
      }
    });
  }

  @override
  void dispose() {
    _pollingTimer?.cancel();
    super.dispose();
  }

  void _copyCode(BuildContext ctx) {
    final code = widget.invoice['qrCode'] as String? ?? '';
    Clipboard.setData(ClipboardData(text: code));
    ScaffoldMessenger.of(ctx).showSnackBar(
      const SnackBar(
        content: Text('Código PIX Copia e Cola copiado!'),
        duration: Duration(seconds: 2),
      ),
    );
  }

  String _formatCurrency(double v) =>
      'R\$ ${v.toStringAsFixed(2).replaceAll('.', ',')}';

  @override
  Widget build(BuildContext context) {
    final qrBase64 = widget.invoice['qrCodeBase64'] as String?;
    final qrCode = widget.invoice['qrCode'] as String? ?? '';
    final amount =
        (widget.invoice['amount'] as num?)?.toDouble() ?? 0.0;

    final content = ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: const Color(0xFF0F111A).withValues(alpha: 0.97),
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: _kPurple.withValues(alpha: 0.2)),
          ),
          child:
              _isPaid ? _buildSuccess() : _buildPayment(context, qrBase64, qrCode, amount),
        ),
      ),
    );

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding:
          const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      child: PopScope(canPop: false, child: content),
    );
  }

  Widget _buildSuccess() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(height: 24),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: _kGreen.withValues(alpha: 0.12),
            shape: BoxShape.circle,
            border: Border.all(color: _kGreen.withValues(alpha: 0.35), width: 2),
          ),
          child: const Icon(Icons.check_rounded, color: _kGreen, size: 64),
        ),
        const SizedBox(height: 24),
        Text(
          'PAGAMENTO APROVADO!',
          style: GoogleFonts.inter(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w900,
            letterSpacing: 1,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          '${widget.planName} ativado com sucesso!\nBoa sorte nos negócios! ✂️🚀',
          textAlign: TextAlign.center,
          style: GoogleFonts.inter(
            color: Colors.white70,
            fontSize: 13,
            height: 1.5,
          ),
        ),
        const SizedBox(height: 24),
      ],
    );
  }

  Widget _buildPayment(
    BuildContext ctx,
    String? qrBase64,
    String qrCode,
    double amount,
  ) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Header
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'PAGAMENTO VIA PIX',
                    style: GoogleFonts.inter(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1,
                    ),
                  ),
                  Text(
                    widget.planName,
                    style: GoogleFonts.inter(
                      color: Colors.white38,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),

        const SizedBox(height: 16),

        // Valor em destaque
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          decoration: BoxDecoration(
            color: _kPurple.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _kPurple.withValues(alpha: 0.3)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.pix, color: _kPurple, size: 22),
              const SizedBox(width: 10),
              Text(
                _formatCurrency(amount),
                style: GoogleFonts.inter(
                  color: _kPurple,
                  fontSize: 26,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),

        Text(
          'Escaneie o QR Code com o app do seu banco:',
          textAlign: TextAlign.center,
          style: GoogleFonts.inter(
            color: Colors.white.withValues(alpha: 0.6),
            fontSize: 13,
          ),
        ),
        const SizedBox(height: 16),

        // QR Code
        if (qrBase64 != null) ...[
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
            ),
            child: (() {
              try {
                return Image.memory(
                  base64Decode(qrBase64),
                  width: 190,
                  height: 190,
                  fit: BoxFit.contain,
                  errorBuilder: (ctx, err, stack) => const SizedBox(
                    width: 190,
                    height: 190,
                    child: Center(
                      child: Icon(Icons.qr_code_2_rounded,
                          color: Colors.black54, size: 80),
                    ),
                  ),
                );
              } catch (_) {
                return const SizedBox(
                  width: 190,
                  height: 190,
                  child: Center(
                    child: Icon(Icons.qr_code_2_rounded,
                        color: Colors.black54, size: 80),
                  ),
                );
              }
            })(),
          ),
        ] else ...[
          Container(
            width: 190,
            height: 190,
            decoration: BoxDecoration(
              color: Colors.white10,
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Center(
              child: Icon(Icons.qr_code_2_rounded,
                  color: Colors.white24, size: 64),
            ),
          ),
        ],

        const SizedBox(height: 16),

        // Copia e Cola
        Text(
          'Ou copie o código Copia e Cola:',
          style: GoogleFonts.inter(
            color: Colors.white.withValues(alpha: 0.35),
            fontSize: 11,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.03),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  qrCode.isEmpty ? 'Gerando código...' : qrCode,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 12,
                    fontFamily: 'monospace',
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                icon: const Icon(Icons.copy_rounded, color: _kPurple, size: 20),
                onPressed: () => _copyCode(ctx),
                constraints: const BoxConstraints(),
                padding: EdgeInsets.zero,
              ),
            ],
          ),
        ),

        const SizedBox(height: 20),

        // Polling indicator
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(
                color: _kPurple,
                strokeWidth: 1.5,
              ),
            ),
            const SizedBox(width: 10),
            Text(
              'Aguardando confirmação do pagamento...',
              style: GoogleFonts.inter(
                color: _kPurple.withValues(alpha: 0.8),
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),

        const SizedBox(height: 12),

        // Botão de fechar (não persistente pois é assinatura, não bloqueio)
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: Text(
            'Fechar e pagar depois',
            style: GoogleFonts.inter(
              color: Colors.white24,
              fontSize: 12,
            ),
          ),
        ),
        const SizedBox(height: 4),
      ],
    );
  }
}
