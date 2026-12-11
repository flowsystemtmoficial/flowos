import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/providers/visibility_provider.dart';
import '../student_plans_page.dart';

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
    final amount = (member['finalAmount'] as num?)?.toDouble() ?? 0.0;
    final dueDay = member['dueDay'] ?? 10;
    final planId = (member['planId'] ?? member['plan']?['id'] ?? '')
        .toString()
        .trim();
    final planName = (member['planName'] ?? member['plan']?['name'] ?? '')
        .toString()
        .trim();
    final hasPlan = planId.isNotEmpty;
    // Sem plano vinculado ≠ aluno de diária. Diária só quando o CT configurar
    // plano daily; aqui tratamos "sem plano" como cadastro incompleto.
    final isUnassigned = !hasPlan && amount <= 0;

    final isPaid = paymentStatus == 'paid';
    final isLate = paymentStatus == 'late';

    Color statusColor;
    IconData statusIcon;
    String statusText;
    String statusSubText;
    String? ctaLabel;
    IconData? ctaIcon;

    final hideValues = ref.watch(hideValuesProvider);

    if (member['status'] == 'inactive') {
      statusColor = Colors.grey;
      statusIcon = Icons.person_off_outlined;
      statusText = 'Cancelou';
      statusSubText = 'Cadastro inativo. O histórico financeiro foi preservado.';
    } else if (member['status'] == 'suspended') {
      statusColor = Colors.blueGrey;
      statusIcon = Icons.pause_circle_outline;
      statusText = 'Plano pausado';
      statusSubText = 'Consulte o CT para retomar os treinos.';
    } else if (isUnassigned) {
      statusColor = Colors.amberAccent;
      statusIcon = Icons.person_off_outlined;
      statusText = 'Plano não definido';
      statusSubText =
          'Peça ao CT para vincular seu plano. Sem plano não há mensalidade.';
      ctaLabel = 'Ver planos';
      ctaIcon = Icons.workspace_premium_rounded;
    } else if (amount <= 0) {
      statusColor = Colors.greenAccent;
      statusIcon = Icons.check_circle_outline_rounded;
      statusText = 'Em dia';
      statusSubText = planName.isNotEmpty
          ? 'Plano $planName · sem cobrança de mensalidade'
          : 'Sem cobrança de mensalidade';
    } else if (isPaid) {
      statusColor = Colors.greenAccent;
      statusIcon = Icons.check_circle_outline_rounded;
      statusText = 'Faturas em dia';
      statusSubText = planName.isNotEmpty
          ? 'Plano $planName · próximo vencimento: dia $dueDay'
          : 'Próximo vencimento: Dia $dueDay';
    } else if (isLate) {
      statusColor = Colors.redAccent;
      statusIcon = Icons.error_outline_rounded;
      statusText = 'Mensalidade atrasada';
      statusSubText = hideValues
          ? 'Valor: R\$ ••••'
          : 'Valor: R\$ ${amount.toStringAsFixed(2)}';
      ctaLabel = 'Pagar Agora';
      ctaIcon = Icons.payment_rounded;
    } else {
      statusColor = Colors.orangeAccent;
      statusIcon = Icons.schedule_outlined;
      statusText = 'Mensalidade pendente';
      statusSubText = hideValues
          ? 'Valor: R\$ •••• • Vence dia $dueDay'
          : 'Valor: R\$ ${amount.toStringAsFixed(2)} • Vence dia $dueDay';
      ctaLabel = 'Pagar Agora';
      ctaIcon = Icons.payment_rounded;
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
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.2,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          statusText,
                          style: TextStyle(
                            color: statusColor,
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          statusSubText,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.55),
                            fontSize: 12,
                            height: 1.3,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (ctaLabel != null) ...[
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
                ElevatedButton(
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (context) => const StudentPlansPage(),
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
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(ctaIcon ?? Icons.payment_rounded, size: 20),
                      const SizedBox(width: 10),
                      Text(
                        ctaLabel,
                        style: const TextStyle(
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
            ],
          ),
        ),
      ),
    );
  }
}
