import 'dart:async';
import 'dart:convert';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/widgets/flow_header.dart';
import '../../../core/network/convex_client.dart';

// ─── Providers ───────────────────────────────────────────────────────────────

final guardianSubscriptionProvider = FutureProvider.autoDispose<Map<String, dynamic>?>((ref) async {
  final convex = ref.watch(convexClientProvider);
  try {
    final raw = await convex.query('gt_billing:getSubscription', {});
    return raw != null ? Map<String, dynamic>.from(raw) : null;
  } catch (e) {
    debugPrint('[SubscriptionProvider] Erro: $e');
    return null;
  }
});

final guardianInvoicesProvider = FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  final convex = ref.watch(convexClientProvider);
  try {
    final raw = await convex.query('gt_billing:getInvoices', {});
    if (raw == null || raw is! List) return [];
    return raw.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  } catch (e) {
    debugPrint('[InvoicesProvider] Erro: $e');
    return [];
  }
});

// ─── Tela Principal ──────────────────────────────────────────────────────────

class GuardianBillingScreen extends ConsumerStatefulWidget {
  const GuardianBillingScreen({super.key});

  @override
  ConsumerState<GuardianBillingScreen> createState() => _GuardianBillingScreenState();
}

class _GuardianBillingScreenState extends ConsumerState<GuardianBillingScreen> {
  bool _isProcessing = false;
  bool _autoPaymentOpened = false;

  void _autoShowFirstAccessPayment() {
    if (_autoPaymentOpened || _isProcessing) return;
    _autoPaymentOpened = true;

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final invoices = ref.read(guardianInvoicesProvider).valueOrNull;
      if (invoices != null) {
        final installationInvoice = invoices.firstWhere(
          (inv) {
            final t = inv['invoiceType'] as String? ?? inv['invoice_type'] as String? ?? '';
            final f = inv['isFirstInvoice'] == true || inv['is_first_invoice'] == true;
            return (t == 'installation' || f) && inv['status'] == 'pending';
          },
          orElse: () => <String, dynamic>{},
        );
        if (installationInvoice.isNotEmpty) {
          _showPixModal(context, installationInvoice, isPersistent: true);
          return;
        }
      }

      // Se não encontrou fatura pronta na lista, gera uma nova de instalação
      await _handlePaymentGeneration(invoiceType: 'installation', isPersistent: true);
    });
  }

  String _formatTimestamp(int? timestamp) {
    if (timestamp == null) return '—';
    final date = DateTime.fromMillisecondsSinceEpoch(timestamp);
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  String _formatCurrency(double amount) {
    return 'R\$ ${amount.toStringAsFixed(2).replaceAll('.', ',')}';
  }

  /// Calcula dias de atraso a partir de due_date (timestamp em ms)
  int _calcDaysOverdue(int? dueDateMs) {
    if (dueDateMs == null) return 0;
    final dueDate = DateTime.fromMillisecondsSinceEpoch(dueDateMs);
    final now = DateTime.now();
    final diff = now.difference(dueDate).inDays;
    return diff > 0 ? diff : 0;
  }

  bool _isOverdue(int? dueDateMs) {
    if (dueDateMs == null) return false;
    return DateTime.fromMillisecondsSinceEpoch(dueDateMs).isBefore(DateTime.now());
  }

  void _showPixModal(BuildContext context, Map<String, dynamic> invoice, {bool isPersistent = false}) {
    showDialog(
      context: context,
      barrierDismissible: !isPersistent,
      builder: (context) => PixPaymentModal(invoice: invoice, isPersistent: isPersistent),
    ).then((isPaid) {
      if (!context.mounted) return;
      ref.invalidate(guardianSubscriptionProvider);
      ref.invalidate(guardianInvoicesProvider);
      if (isPaid == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('✅ Pagamento confirmado! Obrigado.'),
            backgroundColor: Colors.green,
          ),
        );
      } else {
        // Se por algum motivo fechou e for persistente, reabre
        if (isPersistent) {
          _autoPaymentOpened = false;
          final sub = ref.read(guardianSubscriptionProvider).valueOrNull;
          if (sub != null && sub['isFirstAccess'] == true && sub['hasInstallationInvoice'] == true && sub['hasPendingInvoice'] == true) {
            _autoShowFirstAccessPayment();
          }
        }
      }
    });
  }

  /// Gera um PIX para uma fatura existente (que ainda não tem payment_id)
  /// ou cria uma nova fatura do tipo correto
  Future<void> _handlePaymentGeneration({String invoiceType = 'monthly', String? existingInvoiceId, bool isPersistent = false}) async {
    setState(() => _isProcessing = true);
    try {
      final convex = ref.read(convexClientProvider);
      final rawInvoice = await convex.mutation('gt_billing:createPayment', {
        'invoiceType': invoiceType,
        if (existingInvoiceId != null) 'existingInvoiceId': existingInvoiceId,
      });
      if (rawInvoice != null) {
        final invoiceMap = Map<String, dynamic>.from(rawInvoice);
        if (mounted) {
          _showPixModal(context, invoiceMap, isPersistent: isPersistent);
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Falha ao gerar cobrança PIX: $e'),
            backgroundColor: Colors.red.withValues(alpha: 0.8),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final subscriptionAsync = ref.watch(guardianSubscriptionProvider);
    final invoicesAsync = ref.watch(guardianInvoicesProvider);

    final bool isFirstAccessBlocked = subscriptionAsync.valueOrNull?['isFirstAccess'] == true;

    // Escuta o status de faturamento para abrir o modal de primeiro acesso automaticamente
    ref.listen<AsyncValue<Map<String, dynamic>?>>(guardianSubscriptionProvider, (previous, next) {
      if (next.hasValue && next.value != null) {
        final sub = next.value!;
        final isFirst = sub['isFirstAccess'] == true;
        if (isFirst) {
          _autoShowFirstAccessPayment();
        }
      }
    });

    return PopScope(
      canPop: !isFirstAccessBlocked,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        extendBodyBehindAppBar: true,
        appBar: FlowHeader(
          title: 'FATURAMENTO',
          icon: Icons.account_balance_wallet_rounded,
          leading: isFirstAccessBlocked
              ? const SizedBox.shrink()
              : IconButton(
                  icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white),
                  onPressed: () => context.pop(),
                ),
        ),
        body: Stack(
          children: [
            // Background Glow Cyan
            Positioned(
              top: -150,
              left: -50,
              child: Container(
                width: 300,
                height: 300,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFF00E5FF).withValues(alpha: 0.07),
                ),
              ),
            ),
            Positioned(
              bottom: -100,
              right: -80,
              child: Container(
                width: 250,
                height: 250,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.purple.withValues(alpha: 0.04),
                ),
              ),
            ),

            SafeArea(
              child: subscriptionAsync.when(
                loading: () => const Center(
                  child: CircularProgressIndicator(color: Color(0xFF00E5FF)),
                ),
                error: (err, _) => Center(
                  child: Text(
                    'Erro ao carregar faturamento: $err',
                    style: const TextStyle(color: Colors.white70),
                    textAlign: TextAlign.center,
                  ),
                ),
                data: (subscription) {
                  final isActive = subscription != null && subscription['status'] == 'active';
                  final isBlocked = subscription?['isBlocked'] == true;
                  final daysOverdue = (subscription?['daysOverdue'] as num?)?.toInt() ?? 0;
                  final hasPendingInvoice = subscription?['hasPendingInvoice'] == true;
                  final isFirstAccess = subscription?['isFirstAccess'] == true;
                  final hasInstallationInvoice = subscription?['hasInstallationInvoice'] == true;
                  final expiresAt = isActive ? _formatTimestamp(subscription['expiresAt'] as int?) : null;

                  return SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 100),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // BANNER DE INADIMPLÊNCIA (quando atrasado)
                        if (hasPendingInvoice && daysOverdue > 0) ...[
                          _buildOverdueBanner(isBlocked, daysOverdue),
                          const SizedBox(height: 16),
                        ],

                        // BANNER DE PRIMEIRO ACESSO
                        if (isFirstAccess && !hasPendingInvoice == false && hasInstallationInvoice) ...[
                          _buildFirstAccessBanner(),
                          const SizedBox(height: 16),
                        ],

                        
                        const SizedBox(height: 12),
                        _buildPlanCard(isActive, expiresAt, isBlocked, daysOverdue),

                        const SizedBox(height: 28),
                        _buildSectionTitle('FATURAS PENDENTES'),
                        const SizedBox(height: 12),
                        invoicesAsync.when(
                          loading: () => const Center(
                            child: Padding(
                              padding: EdgeInsets.all(24),
                              child: CircularProgressIndicator(color: Color(0xFF00E5FF)),
                            ),
                          ),
                          error: (err, _) => Text(
                            'Erro ao buscar faturas: $err',
                            style: const TextStyle(color: Colors.white30),
                          ),
                          data: (invoices) => _buildInvoiceList(
                            invoices,
                            isActive: isActive,
                            expiresAt: expiresAt,
                          ),
                        ),

                        const SizedBox(height: 28),
                        _buildSectionTitle('HISTÓRICO DE PAGAMENTOS'),
                        const SizedBox(height: 12),
                        invoicesAsync.when(
                          loading: () => const SizedBox.shrink(),
                          error: (err, _) => const SizedBox.shrink(),
                          data: (invoices) => _buildPaymentHistoryList(invoices),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(
        color: Colors.white30,
        fontSize: 10,
        fontWeight: FontWeight.w900,
        letterSpacing: 2,
      ),
    );
  }

  // ─── Banner de Inadimplência ───────────────────────────────────────────────
  Widget _buildOverdueBanner(bool isBlocked, int daysOverdue) {
    final color = isBlocked ? Colors.red : Colors.orange;
    final icon = isBlocked ? Icons.lock_rounded : Icons.warning_amber_rounded;
    final title = isBlocked
        ? '⛔ ACESSO BLOQUEADO — $daysOverdue dias em atraso'
        : '⚠️ Pagamento Atrasado — $daysOverdue dia${daysOverdue > 1 ? 's' : ''} de atraso';
    final subtitle = isBlocked
        ? 'Todos os recursos estão suspensos. Regularize para reativar o rastreamento.'
        : 'O acesso será suspenso em ${3 - daysOverdue} dia${(3 - daysOverdue) != 1 ? 's' : ''}. Pague já para não perder o rastreamento.';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.3), width: 1.5),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: color,
                    fontWeight: FontWeight.w900,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: TextStyle(
                    color: color.withValues(alpha: 0.75),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ─── Banner de Primeiro Acesso ─────────────────────────────────────────────
  Widget _buildFirstAccessBanner() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF00E5FF).withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFF00E5FF).withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          const Icon(Icons.rocket_launch_rounded, color: Color(0xFF00E5FF), size: 22),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Bem-vindo ao Sentinela GPS!',
                  style: TextStyle(
                    color: Color(0xFF00E5FF),
                    fontWeight: FontWeight.w900,
                    fontSize: 13,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'Para ativar o rastreamento, realize o pagamento da taxa de instalação + 1ª mensalidade.',
                  style: TextStyle(
                    color: Colors.white60,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ─── Card do Plano ─────────────────────────────────────────────────────────
  Widget _buildPlanCard(bool isActive, String? expiresAt, bool isBlocked, int daysOverdue) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: const Color(0xFF0B0C10).withValues(alpha: 0.8),
            borderRadius: BorderRadius.circular(28),
            border: Border.all(
              color: isBlocked
                  ? Colors.red.withValues(alpha: 0.2)
                  : Colors.white.withValues(alpha: 0.1),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'PLANO INICIAL',
                        style: TextStyle(
                          color: Color(0xFF00E5FF),
                          fontSize: 12,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _formatCurrency(40.00),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 32,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const Text(
                        'por mês / veículo cadastrado',
                        style: TextStyle(color: Colors.white38, fontSize: 12),
                      ),
                    ],
                  ),
                  _buildStatusBadge(isActive, isBlocked, daysOverdue),
                ],
              ),
              if (isActive && expiresAt != null) ...[
                const SizedBox(height: 16),
                const Divider(color: Colors.white10),
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Icon(Icons.date_range, color: Colors.green, size: 16),
                    const SizedBox(width: 8),
                    Text(
                      'Vencimento em $expiresAt',
                      style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatusBadge(bool isActive, bool isBlocked, int daysOverdue) {
    Color color;
    String label;

    if (isBlocked) {
      color = Colors.red;
      label = 'BLOQUEADO';
    } else if (isActive) {
      color = Colors.green;
      label = 'ATIVO';
    } else {
      color = Colors.orange;
      label = 'PENDENTE';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.bold,
          letterSpacing: 0.5,
        ),
      ),
    );
  }



  // ─── Lista de Faturas ──────────────────────────────────────────────────────
  Widget _buildInvoiceList(List<Map<String, dynamic>> invoices, {required bool isActive, required String? expiresAt}) {
    // Exibe apenas as faturas que estão com status 'pending'
    final pendingInvoices = invoices.where((inv) => (inv['status'] as String? ?? 'pending') == 'pending').toList();

    if (pendingInvoices.isEmpty) {
      if (isActive && expiresAt != null) {
        return _buildAdvanceInvoiceItem(expiresAt);
      }
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: const Color(0xFF0B0C10).withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
        ),
        child: const Center(
          child: Text(
            'Nenhuma fatura pendente.',
            style: TextStyle(color: Colors.white38, fontSize: 13),
          ),
        ),
      );
    }

    return Column(
      children: pendingInvoices.map((inv) => _buildInvoiceItem(inv)).toList(),
    );
  }

  // ─── Histórico de Pagamentos ───────────────────────────────────────────────
  Widget _buildPaymentHistoryList(List<Map<String, dynamic>> invoices) {
    // Exibe faturas já concluídas (pagas ou com falha), mais recentes primeiro
    final history = invoices.where((inv) {
      final status = inv['status'] as String? ?? 'pending';
      return status == 'paid' || status == 'failed';
    }).toList()
      ..sort((a, b) {
        int tsOf(Map<String, dynamic> inv) {
          final paidAt = (inv['paidAt'] as num?)?.toInt() ?? (inv['paid_at'] as num?)?.toInt();
          final createdAt = (inv['createdAt'] as num?)?.toInt() ?? (inv['created_at'] as num?)?.toInt();
          return paidAt ?? createdAt ?? 0;
        }
        return tsOf(b).compareTo(tsOf(a));
      });

    if (history.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: const Color(0xFF0B0C10).withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
        ),
        child: const Center(
          child: Text(
            'Nenhum pagamento realizado ainda.',
            style: TextStyle(color: Colors.white38, fontSize: 13),
          ),
        ),
      );
    }

    return Column(
      children: history.map((inv) => _buildInvoiceItem(inv)).toList(),
    );
  }

  Widget _buildAdvanceInvoiceItem(String expiresAt) {
    final statusColor = const Color(0xFF00E5FF);
    final statusIcon = Icons.payments_outlined;
    final statusLabel = '';
    final typeLabel = 'Próxima Mensalidade';

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
          child: InkWell(
            onTap: () => _handlePaymentGeneration(
              invoiceType: 'monthly',
            ),
            borderRadius: BorderRadius.circular(20),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF0B0C10).withValues(alpha: 0.8),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: const Color(0xFF00E5FF).withValues(alpha: 0.25),
                  width: 1.0,
                ),
              ),
              child: Row(
                children: [
                  // Ícone
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.08),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(statusIcon, color: statusColor, size: 20),
                  ),
                  const SizedBox(width: 14),

                  // Info central
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          typeLabel,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Vencimento estimado: $expiresAt',
                          style: const TextStyle(
                            color: Colors.white38,
                            fontSize: 11,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Adiantar o pagamento',
                          style: TextStyle(
                            color: const Color(0xFF00E5FF).withValues(alpha: 0.7),
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Valor e status
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        _formatCurrency(40.00),
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        statusLabel,
                        style: TextStyle(
                          color: statusColor,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildInvoiceItem(Map<String, dynamic> inv) {
    final status = inv['status'] as String? ?? 'pending';
    final bool isPaid = status == 'paid';
    final bool isPending = status == 'pending';
    final bool isFailed = status == 'failed';

    final invoiceType = inv['invoiceType'] as String? ?? inv['invoice_type'] as String? ?? 'monthly';
    final bool isInstallation = invoiceType == 'installation';
    final bool isFirstInvoice = inv['isFirstInvoice'] == true || inv['is_first_invoice'] == true;

    // Datas
    final dueDateMs = (inv['dueDate'] as num?)?.toInt() ?? (inv['due_date'] as num?)?.toInt();
    final createdAtMs = (inv['createdAt'] as num?)?.toInt() ?? (inv['created_at'] as num?)?.toInt();
    final paidAtMs = (inv['paidAt'] as num?)?.toInt() ?? (inv['paid_at'] as num?)?.toInt();

    final dueDateStr = dueDateMs != null ? _formatTimestamp(dueDateMs) : _formatTimestamp(createdAtMs);
    final paidAtStr = paidAtMs != null ? _formatTimestamp(paidAtMs) : null;

    final amount = (inv['amount'] as num?)?.toDouble() ?? 40.0;
    final bool overdue = isPending && _isOverdue(dueDateMs);
    final int daysOverdue = isPending ? _calcDaysOverdue(dueDateMs) : 0;

    // Cores e labels
    Color statusColor;
    IconData statusIcon;
    String statusLabel;
    String typeLabel;

    if (isPaid) {
      statusColor = Colors.green;
      statusIcon = Icons.check_circle_outline_rounded;
      statusLabel = 'Pago';
    } else if (isFailed) {
      statusColor = Colors.red;
      statusIcon = Icons.error_outline_rounded;
      statusLabel = 'Falhou';
    } else if (overdue) {
      statusColor = daysOverdue >= 3 ? Colors.red : Colors.orange;
      statusIcon = Icons.warning_amber_rounded;
      statusLabel = daysOverdue > 0 ? '$daysOverdue dia${daysOverdue > 1 ? 's' : ''} atrasado' : 'Vence hoje';
    } else {
      statusColor = const Color(0xFF00E5FF);
      statusIcon = Icons.qr_code_2_rounded;
      statusLabel = 'Pendente';
    }

    if (isFirstInvoice || isInstallation) {
      typeLabel = 'Taxa de Instalação + 1ª Mensalidade';
    } else {
      typeLabel = 'Mensalidade';
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
          child: InkWell(
            onTap: isPending
                ? () => _handlePaymentGeneration(
                      invoiceType: isInstallation ? 'installation' : 'monthly',
                      existingInvoiceId: inv['_id'] as String?,
                    )
                : null,
            borderRadius: BorderRadius.circular(20),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF0B0C10).withValues(alpha: 0.8),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: overdue
                      ? statusColor.withValues(alpha: 0.3)
                      : isPending
                          ? const Color(0xFF00E5FF).withValues(alpha: 0.2)
                          : Colors.white.withValues(alpha: 0.08),
                  width: overdue ? 1.5 : 1.0,
                ),
              ),
              child: Row(
                children: [
                  // Ícone de status
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.08),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(statusIcon, color: statusColor, size: 20),
                  ),
                  const SizedBox(width: 14),

                  // Info central
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Tipo de fatura
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                typeLabel,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                            if (isFirstInvoice)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: Colors.purple.withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: Colors.purple.withValues(alpha: 0.3)),
                                ),
                                child: const Text(
                                  '1º acesso',
                                  style: TextStyle(
                                    color: Colors.purple,
                                    fontSize: 9,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        // Datas
                        Text(
                          isPaid && paidAtStr != null
                              ? 'Pago em $paidAtStr'
                              : 'Vencimento: $dueDateStr',
                          style: TextStyle(
                            color: isPaid
                                ? Colors.green.withValues(alpha: 0.8)
                                : overdue
                                    ? statusColor.withValues(alpha: 0.85)
                                    : Colors.white38,
                            fontSize: 11,
                          ),
                        ),
                        if (isPending && !overdue) ...[
                          const SizedBox(height: 2),
                          Text(
                            'Toque para pagar via PIX',
                            style: TextStyle(
                              color: const Color(0xFF00E5FF).withValues(alpha: 0.7),
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),

                  // Valor e status
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        _formatCurrency(amount),
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        statusLabel,
                        style: TextStyle(
                          color: statusColor,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ─── Card de Ação de Pagamento ─────────────────────────────────────────────
  Widget _buildPaymentActionCard({
    required bool isSubscribed,
    required bool isBlocked,
    required bool isFirstAccess,
    required bool hasInstallationInvoice,
    required List<Map<String, dynamic>> invoices,
  }) {
    final pendingInvoices = invoices.where((inv) => inv['status'] == 'pending').toList();

    // Filtra instalação
    final Map<String, dynamic> installationPending = pendingInvoices.firstWhere(
      (inv) {
        final t = inv['invoiceType'] as String? ?? inv['invoice_type'] as String? ?? '';
        final f = inv['isFirstInvoice'] == true || inv['is_first_invoice'] == true;
        return t == 'installation' || f;
      },
      orElse: () => <String, dynamic>{},
    );

    // Filtra mensal
    final Map<String, dynamic> monthlyPending = pendingInvoices.firstWhere(
      (inv) {
        final t = inv['invoiceType'] as String? ?? inv['invoice_type'] as String? ?? '';
        final f = inv['isFirstInvoice'] == true || inv['is_first_invoice'] == true;
        return (t == 'monthly' || t == '') && !f;
      },
      orElse: () => <String, dynamic>{},
    );

    final bool hasInstallationPending = installationPending.isNotEmpty;
    final bool hasMonthlyPending = monthlyPending.isNotEmpty;
    final bool isInstallationFlow = isFirstAccess || hasInstallationPending;

    // Se não houver pendências e não for primeiro acesso, mostramos a mensagem de Tudo em Dia
    if (!isInstallationFlow && !hasMonthlyPending) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: const Color(0xFF0B0C10).withValues(alpha: 0.8),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.1),
              ),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.green.withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.check_circle_outline_rounded,
                    color: Colors.green,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 16),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'ASSINATURA EM DIA',
                        style: TextStyle(
                          color: Colors.green,
                          fontWeight: FontWeight.w900,
                          fontSize: 13,
                          letterSpacing: 0.5,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'Tudo certo! As próximas mensalidades serão geradas automaticamente e aparecerão aqui quando estiverem prontas para o pagamento.',
                        style: TextStyle(color: Colors.white60, fontSize: 12),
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

    // Caso contrário, existe uma fatura pendente a pagar (instalação ou mensalidade)
    String actionTitle;
    String actionSubtitle;
    String buttonLabel;
    String? existingInvoiceIdForPayment;
    String invoiceTypeForPayment;
    Color buttonColor;

    if (isInstallationFlow) {
      actionTitle = 'Primeiro Acesso — Taxa de Instalação';
      actionSubtitle = 'R\$ 50 (instalação) + R\$ 40 (mensalidade) = R\$ 90,00';
      buttonLabel = 'PAGAR R\$ 90,00 (INSTALAÇÃO + MENSALIDADE)';
      invoiceTypeForPayment = 'installation';
      existingInvoiceIdForPayment = hasInstallationPending ? installationPending['_id'] as String? : null;
      buttonColor = Colors.purple;
    } else {
      final dueDateMs = (monthlyPending['dueDate'] as num?)?.toInt() ?? (monthlyPending['due_date'] as num?)?.toInt();
      final dueDateStr = dueDateMs != null ? _formatTimestamp(dueDateMs) : '—';
      actionTitle = 'Mensalidade Pendente';
      actionSubtitle = 'Vence em: $dueDateStr';
      buttonLabel = 'PAGAR MENSALIDADE (R\$ 40,00)';
      invoiceTypeForPayment = 'monthly';
      existingInvoiceIdForPayment = monthlyPending['_id'] as String?;
      buttonColor = const Color(0xFF00E5FF);
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: const Color(0xFF0B0C10).withValues(alpha: 0.8),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: isBlocked
                  ? Colors.red.withValues(alpha: 0.2)
                  : Colors.white.withValues(alpha: 0.1),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Cabeçalho
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: buttonColor.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      isInstallationFlow ? Icons.home_work_rounded : Icons.payment_rounded,
                      color: buttonColor,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          actionTitle,
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                        ),
                        Text(
                          actionSubtitle,
                          style: const TextStyle(color: Colors.white38, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              // Detalhamento da taxa de instalação
              if (isInstallationFlow) ...[
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.purple.withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.purple.withValues(alpha: 0.15)),
                  ),
                  child: Column(
                    children: [
                      _buildPriceRow('Taxa de Instalação', 'R\$ 50,00', Colors.purple),
                      const SizedBox(height: 8),
                      _buildPriceRow('1ª Mensalidade', 'R\$ 40,00', const Color(0xFF00E5FF)),
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 8),
                        child: Divider(color: Colors.white10),
                      ),
                      _buildPriceRow('TOTAL', 'R\$ 90,00', Colors.white, bold: true),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 16),

              // Botão de pagamento
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: _isProcessing
                      ? null
                      : () => _handlePaymentGeneration(
                            invoiceType: invoiceTypeForPayment,
                            existingInvoiceId: existingInvoiceIdForPayment,
                          ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: buttonColor,
                    foregroundColor: Colors.black,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    elevation: 0,
                  ),
                  child: _isProcessing
                      ? SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            color: buttonColor == Colors.purple ? Colors.white : Colors.black,
                            strokeWidth: 2,
                          ),
                        )
                      : Text(
                          buttonLabel,
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.5,
                            fontSize: 13,
                            color: buttonColor == Colors.purple ? Colors.white : Colors.black,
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

  Widget _buildPriceRow(String label, String value, Color color, {bool bold = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            color: color.withValues(alpha: bold ? 1.0 : 0.8),
            fontSize: bold ? 14 : 13,
            fontWeight: bold ? FontWeight.w900 : FontWeight.normal,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            color: color,
            fontSize: bold ? 14 : 13,
            fontWeight: bold ? FontWeight.w900 : FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

// ─── Modal PIX ───────────────────────────────────────────────────────────────

class PixPaymentModal extends ConsumerStatefulWidget {
  final Map<String, dynamic> invoice;
  final bool isPersistent;
  const PixPaymentModal({super.key, required this.invoice, this.isPersistent = false});

  @override
  ConsumerState<PixPaymentModal> createState() => _PixPaymentModalState();
}

class _PixPaymentModalState extends ConsumerState<PixPaymentModal> {
  Timer? _pollingTimer;
  bool _isPaid = false;

  @override
  void initState() {
    super.initState();
    _pollingTimer = Timer.periodic(const Duration(seconds: 5), (timer) async {
      try {
        final convex = ref.read(convexClientProvider);
        final rawInvoices = await convex.query('gt_billing:getInvoices', {});
        if (rawInvoices is List) {
          final matched = rawInvoices.firstWhere(
            (inv) => inv['_id'] == widget.invoice['_id'],
            orElse: () => null,
          );
          if (matched != null && matched['status'] == 'paid') {
            _pollingTimer?.cancel();
            setState(() => _isPaid = true);
            await Future.delayed(const Duration(seconds: 2));
            if (mounted) Navigator.of(context).pop(true);
          }
        }
      } catch (e) {
        debugPrint('[PixModal Polling] Erro: $e');
      }
    });
  }

  @override
  void dispose() {
    _pollingTimer?.cancel();
    super.dispose();
  }

  void _copyPixCode(BuildContext context) {
    final qrCodeStr = widget.invoice['qrCode'] as String? ?? '';
    Clipboard.setData(ClipboardData(text: qrCodeStr));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Código PIX Copia e Cola copiado!'),
        duration: Duration(seconds: 2),
      ),
    );
  }

  String _formatCurrency(double amount) {
    return 'R\$ ${amount.toStringAsFixed(2).replaceAll('.', ',')}';
  }

  @override
  Widget build(BuildContext context) {
    final qrCodeBase64 = widget.invoice['qrCodeBase64'] as String?;
    final qrCodeStr = widget.invoice['qrCode'] as String? ?? '';
    final amount = (widget.invoice['amount'] as num?)?.toDouble() ?? 40.0;
    final invoiceType = widget.invoice['invoiceType'] as String? ??
        widget.invoice['invoice_type'] as String? ?? 'monthly';
    final bool isInstallation = invoiceType == 'installation' ||
        widget.invoice['isFirstInvoice'] == true ||
        widget.invoice['is_first_invoice'] == true;

    final dialogContent = ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: const Color(0xFF0F111A).withValues(alpha: 0.95),
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
          ),
          child: _isPaid
              ? _buildSuccessState()
              : _buildPaymentState(context, qrCodeBase64, qrCodeStr, amount, isInstallation),
        ),
      ),
    );

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      child: widget.isPersistent
          ? PopScope(
              canPop: false,
              child: dialogContent,
            )
          : dialogContent,
    );
  }

  Widget _buildSuccessState() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(height: 24),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.green.withValues(alpha: 0.1),
            shape: BoxShape.circle,
            border: Border.all(color: Colors.green.withValues(alpha: 0.3), width: 2),
          ),
          child: const Icon(Icons.check_rounded, color: Colors.green, size: 64),
        ),
        const SizedBox(height: 24),
        const Text(
          'PAGAMENTO APROVADO!',
          style: TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w900,
            letterSpacing: 1,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Sua assinatura está ativa. Seu veículo está seguro! 🛡️',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.white70, fontSize: 13),
        ),
        const SizedBox(height: 24),
      ],
    );
  }

  Widget _buildPaymentState(
    BuildContext context,
    String? qrCodeBase64,
    String qrCodeStr,
    double amount,
    bool isInstallation,
  ) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Cabeçalho
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'PAGAMENTO VIA PIX',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1,
                    ),
                  ),
                  if (isInstallation)
                    const Text(
                      'Taxa de Instalação + 1ª Mensalidade',
                      style: TextStyle(color: Colors.white38, fontSize: 11),
                    ),
                ],
              ),
            ),
            if (!widget.isPersistent)
              IconButton(
                icon: const Icon(Icons.close_rounded, color: Colors.white38),
                onPressed: () => Navigator.of(context).pop(false),
              ),
          ],
        ),

        // Valor em destaque
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
          decoration: BoxDecoration(
            color: const Color(0xFF00E5FF).withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFF00E5FF).withValues(alpha: 0.2)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.pix, color: Color(0xFF00E5FF), size: 20),
              const SizedBox(width: 8),
              Text(
                _formatCurrency(amount),
                style: const TextStyle(
                  color: Color(0xFF00E5FF),
                  fontSize: 22,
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
          style: TextStyle(color: Colors.white.withValues(alpha: 0.6), fontSize: 13),
        ),
        const SizedBox(height: 16),

        // QR Code
        if (qrCodeBase64 != null) ...[
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Image.memory(
              base64Decode(qrCodeBase64),
              width: 180,
              height: 180,
              fit: BoxFit.contain,
            ),
          ),
        ] else ...[
          Container(
            width: 180,
            height: 180,
            decoration: BoxDecoration(
              color: Colors.white10,
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Center(
              child: Icon(Icons.qr_code_2_rounded, color: Colors.white24, size: 64),
            ),
          ),
        ],

        const SizedBox(height: 16),
        Text(
          'Ou use o código Copia e Cola:',
          style: TextStyle(color: Colors.white.withValues(alpha: 0.35), fontSize: 11),
        ),
        const SizedBox(height: 8),

        // Copia e Cola
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.03),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  qrCodeStr.isEmpty ? 'Gerando código...' : qrCodeStr,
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
                icon: const Icon(Icons.copy_rounded, color: Color(0xFF00E5FF), size: 20),
                onPressed: () => _copyPixCode(context),
                constraints: const BoxConstraints(),
                padding: EdgeInsets.zero,
              ),
            ],
          ),
        ),

        const SizedBox(height: 20),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(color: Color(0xFF00E5FF), strokeWidth: 1.5),
            ),
            const SizedBox(width: 10),
            Text(
              'Aguardando confirmação do pagamento...',
              style: TextStyle(
                color: const Color(0xFF00E5FF).withValues(alpha: 0.8),
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}
