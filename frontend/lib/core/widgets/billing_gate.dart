import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../network/convex_client.dart';

// Provider que verifica status de inadimplência do usuário atual
final billingStatusProvider = FutureProvider.autoDispose<Map<String, dynamic>>((ref) async {
  final convex = ref.watch(convexClientProvider);
  try {
    final raw = await convex.query('gt_billing:checkOverdueStatus', {});
    if (raw == null) return {'isBlocked': false, 'daysOverdue': 0, 'hasPendingInvoice': false, 'isFirstAccess': false, 'hasInstallationInvoice': false};
    return Map<String, dynamic>.from(raw);
  } catch (e) {
    debugPrint('[BillingGate] Erro ao checar status: $e');
    return {'isBlocked': false, 'daysOverdue': 0, 'hasPendingInvoice': false, 'isFirstAccess': false, 'hasInstallationInvoice': false};
  }
});

/// Widget que envolve telas do Sentinela GPS e bloqueia o acesso
/// quando o usuário está inadimplente há 3+ dias.
/// O bloqueio é feito via overlay — o usuário só pode ir para /billing.
class BillingGate extends ConsumerWidget {
  final Widget child;
  const BillingGate({super.key, required this.child});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final billingAsync = ref.watch(billingStatusProvider);

    return billingAsync.when(
      loading: () => child,
      error: (_, __) => child,
      data: (status) {
        final bool isBlocked = status['isBlocked'] == true;
        final int daysOverdue = (status['daysOverdue'] as num?)?.toInt() ?? 0;
        final bool hasPendingInvoice = status['hasPendingInvoice'] == true;
        final int? pendingDueDateMs = (status['pendingDueDate'] as num?)?.toInt();
        final bool isFirstAccess = status['isFirstAccess'] == true;

        return Stack(
          children: [
            child,

            // Banner de aviso (1-2 dias de atraso, não bloqueado ainda)
            if (!isBlocked && hasPendingInvoice && daysOverdue > 0)
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: _OverdueBanner(
                  daysOverdue: daysOverdue,
                  pendingDueDateMs: pendingDueDateMs,
                  onPayNow: () => context.push('/billing'),
                ),
              ),

            // Overlay de bloqueio completo (3+ dias de atraso ou taxa de instalação pendente)
            if (isBlocked)
              _BlockedOverlay(
                daysOverdue: daysOverdue,
                isFirstAccess: isFirstAccess,
                onGoToBilling: () => context.go('/billing'),
              ),
          ],
        );
      },
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Banner de aviso (quando atrasado mas ainda não bloqueado)
// ─────────────────────────────────────────────────────────────────────────────
class _OverdueBanner extends StatelessWidget {
  final int daysOverdue;
  final int? pendingDueDateMs;
  final VoidCallback onPayNow;

  const _OverdueBanner({
    required this.daysOverdue,
    required this.pendingDueDateMs,
    required this.onPayNow,
  });

  @override
  Widget build(BuildContext context) {
    final bool isUrgent = daysOverdue >= 1;
    final color = isUrgent ? Colors.orange : const Color(0xFF00E5FF);
    final bgColor = isUrgent ? Colors.orange.withValues(alpha: 0.15) : const Color(0xFF00E5FF).withValues(alpha: 0.1);

    return SafeArea(
      bottom: false,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onPayNow,
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: color.withValues(alpha: 0.4)),
            ),
            child: Row(
              children: [
                Icon(
                  isUrgent ? Icons.warning_amber_rounded : Icons.info_outline,
                  color: color,
                  size: 18,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    daysOverdue == 0
                        ? 'Você tem uma fatura vencendo hoje! Toque para pagar.'
                        : 'Fatura atrasada há $daysOverdue dia${daysOverdue > 1 ? 's' : ''}. O acesso será bloqueado em breve.',
                    style: TextStyle(
                      color: color,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'PAGAR',
                    style: TextStyle(
                      color: color,
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.5,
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

// ─────────────────────────────────────────────────────────────────────────────
// Overlay de bloqueio completo (3+ dias de atraso)
// ─────────────────────────────────────────────────────────────────────────────
class _BlockedOverlay extends StatelessWidget {
  final int daysOverdue;
  final bool isFirstAccess;
  final VoidCallback onGoToBilling;

  const _BlockedOverlay({
    required this.daysOverdue,
    this.isFirstAccess = false,
    required this.onGoToBilling,
  });

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: ClipRect(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
          child: Container(
            color: const Color(0xFF0B0C10).withValues(alpha: 0.92),
            child: SafeArea(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 32),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      // Ícone de bloqueio
                      Container(
                        width: 100,
                        height: 100,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: isFirstAccess
                              ? Colors.purple.withValues(alpha: 0.1)
                              : Colors.red.withValues(alpha: 0.1),
                          border: Border.all(
                            color: isFirstAccess
                                ? Colors.purple.withValues(alpha: 0.3)
                                : Colors.red.withValues(alpha: 0.3),
                            width: 2,
                          ),
                        ),
                        child: Icon(
                          isFirstAccess ? Icons.rocket_launch_rounded : Icons.lock_rounded,
                          color: isFirstAccess ? Colors.purple : Colors.red,
                          size: 48,
                        ),
                      ),
                      const SizedBox(height: 28),

                      // Título
                      Text(
                        isFirstAccess ? 'PRIMEIRO ACESSO PENDENTE' : 'ACESSO SUSPENSO',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.5,
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Subtítulo
                      Text(
                        isFirstAccess
                            ? 'Sua conta necessita da ativação inicial. Para começar a usar o Sentinela GPS, realize o pagamento da taxa de instalação.'
                            : 'Sua conta está com pagamento em atraso há $daysOverdue dias. '
                              'Para continuar usando o Sentinela GPS, regularize seu pagamento.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.65),
                          fontSize: 14,
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Alerta de prazo
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                        decoration: BoxDecoration(
                          color: isFirstAccess
                              ? Colors.purple.withValues(alpha: 0.08)
                              : Colors.red.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isFirstAccess
                                ? Colors.purple.withValues(alpha: 0.2)
                                : Colors.red.withValues(alpha: 0.2),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              isFirstAccess ? Icons.info_outline : Icons.warning_amber_rounded,
                              color: isFirstAccess ? Colors.purple : Colors.red,
                              size: 16,
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                isFirstAccess
                                    ? 'O rastreamento estará disponível imediatamente após a confirmação do pagamento.'
                                    : 'Rastreamento e todos os recursos estão suspensos até regularização.',
                                style: TextStyle(
                                  color: isFirstAccess
                                      ? Colors.purple.withValues(alpha: 0.85)
                                      : Colors.red.withValues(alpha: 0.85),
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 32),

                      // Botão principal
                      SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: ElevatedButton(
                          onPressed: onGoToBilling,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: isFirstAccess ? Colors.purple : const Color(0xFF00E5FF),
                            foregroundColor: isFirstAccess ? Colors.white : Colors.black,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                            elevation: 0,
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                isFirstAccess ? Icons.rocket_launch_rounded : Icons.payment_rounded,
                                size: 20,
                              ),
                              const SizedBox(width: 10),
                              Text(
                                isFirstAccess ? 'PAGAR TAXA DE ADESÃO' : 'REGULARIZAR PAGAMENTO',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 0.5,
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Suporte
                      TextButton(
                        onPressed: () => context.push('/settings/support'),
                        child: Text(
                          'Falar com o suporte',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.4),
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
