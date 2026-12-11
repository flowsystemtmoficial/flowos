import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/providers/visibility_provider.dart';

class PaymentFunnelChart extends ConsumerWidget {
  final Map<String, dynamic>? stats;

  const PaymentFunnelChart({super.key, required this.stats});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hideValues = ref.watch(hideValuesProvider);
    
    final funnel = stats?['paymentFunnel'] as Map<String, dynamic>?;
    final generated = (funnel?['generated'] as num?)?.toInt() ?? 0;
    final paidOnTime = (funnel?['paidOnTime'] as num?)?.toInt() ?? 0;
    final paidLate = (funnel?['paidLate'] as num?)?.toInt() ?? 0;
    final pending = (funnel?['pending'] as num?)?.toInt() ?? 0;
    final late = (funnel?['late'] as num?)?.toInt() ?? 0;

    final hasData = generated > 0;

    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16.0, sigmaY: 16.0),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: const Color(0xFF09090B),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: const Color(0xFF1F2937)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.15),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.filter_alt_outlined, color: Color(0xFF00F0FF), size: 24),
                  SizedBox(width: 12),
                  Text(
                    'Status de Pagamentos do Mês',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      letterSpacing: 0.2,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              if (!hasData)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 20),
                  child: Center(
                    child: Text(
                      'Nenhum pagamento gerado neste mês.',
                      style: TextStyle(color: Colors.white54, fontSize: 14),
                    ),
                  ),
                )
              else
                ...[
                  _buildFunnelStage('Emitidos', generated, generated, Colors.white, hideValues),
                  _buildFunnelStage('Pagos em Dia', paidOnTime, generated, Colors.greenAccent, hideValues),
                  _buildFunnelStage('Pagos c/ Atraso', paidLate, generated, Colors.purpleAccent, hideValues),
                  _buildFunnelStage('Pendentes (No Prazo)', pending, generated, const Color(0xFFFF6D00), hideValues),
                  _buildFunnelStage('Atrasados', late, generated, Colors.redAccent, hideValues),
                ]
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFunnelStage(String label, int count, int total, Color color, bool hideValues) {
    final percentage = total > 0 ? (count / total) : 0.0;
    
    return Padding(
      padding: const EdgeInsets.only(bottom: 16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        label,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              Row(
                children: [
                  Text(
                    hideValues ? '•••' : '$count',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 40,
                    child: Text(
                      hideValues ? '••%' : '${(percentage * 100).toStringAsFixed(0)}%',
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        color: color.withValues(alpha: 0.8),
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: percentage,
              minHeight: 6,
              backgroundColor: Colors.white.withValues(alpha: 0.05),
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),
        ],
      ),
    );
  }
}
