import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/providers/visibility_provider.dart';
import '../student_invoices_page.dart';

class FinancialCard extends ConsumerWidget {
  final Map<String, dynamic> member;
  final VoidCallback onRefresh;

  const FinancialCard({
    super.key,
    required this.member,
    required this.onRefresh,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final paymentStatus = member['paymentStatus'] ?? 'pending';
    final amount = (member['finalAmount'] ?? 0.0).toDouble();
    final dueDay = member['dueDay'] ?? 10;
    
    final isPaid = paymentStatus == 'paid';
    final isLate = paymentStatus == 'late';
    
    Color statusColor;
    IconData statusIcon;
    String statusText;
    String statusSubText;

    final hideValues = ref.watch(hideValuesProvider);

    if (isPaid) {
      statusColor = Colors.greenAccent;
      statusIcon = Icons.check_circle_outline_rounded;
      statusText = 'Faturas em dia';
      statusSubText = 'Próximo vencimento: Dia $dueDay';
    } else if (isLate) {
      statusColor = Colors.redAccent;
      statusIcon = Icons.error_outline_rounded;
      statusText = 'Mensalidade atrasada';
      statusSubText = hideValues ? 'Valor: R\$ ••••' : 'Valor: R\$ ${amount.toStringAsFixed(2)}';
    } else {
      statusColor = Colors.orangeAccent;
      statusIcon = Icons.schedule_outlined;
      statusText = 'Mensalidade pendente';
      statusSubText = hideValues ? 'Valor: R\$ •••• • Vence dia $dueDay' : 'Valor: R\$ ${amount.toStringAsFixed(2)} • Vence dia $dueDay';
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.03),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: statusColor.withValues(alpha: 0.25), width: 1.2),
            boxShadow: [
              BoxShadow(
                color: statusColor.withValues(alpha: 0.08),
                blurRadius: 24,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: statusColor.withValues(alpha: 0.2), width: 1),
                    ),
                    child: Icon(statusIcon, color: statusColor, size: 28),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'SITUAÇÃO FINANCEIRA',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.4),
                            fontSize: 10,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.5,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          statusText,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            letterSpacing: -0.3,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          statusSubText,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.6),
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Container(
                height: 1,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Colors.white.withValues(alpha: 0.0),
                      Colors.white.withValues(alpha: 0.08),
                      Colors.white.withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              if (!isPaid) ...[
                ElevatedButton(
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (context) => const StudentInvoicesPage(),
                      ),
                    ).then((_) {
                      onRefresh();
                    });
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: statusColor,
                    foregroundColor: Colors.black,
                    elevation: 8,
                    shadowColor: statusColor.withValues(alpha: 0.4),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.payment_rounded, size: 20, fontWeight: FontWeight.bold),
                      SizedBox(width: 10),
                      Text(
                        'Pagar Agora',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],
              OutlinedButton(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (context) => const StudentInvoicesPage(),
                    ),
                  ).then((_) {
                    onRefresh();
                  });
                },
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: BorderSide(color: Colors.white.withValues(alpha: 0.15)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.receipt_long_rounded, size: 20),
                    SizedBox(width: 10),
                    Text(
                      'Histórico de Faturas',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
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
    );
  }
}

