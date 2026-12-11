import 'package:flutter/material.dart';

class OperationsSummary extends StatelessWidget {
  final Map<String, dynamic> dashboard;
  const OperationsSummary({super.key, required this.dashboard});

  @override
  Widget build(BuildContext context) {
    final digests = (dashboard['digests'] as List?) ?? [];
    final heartbeat = DateTime.tryParse(
      dashboard['heartbeatAt']?.toString() ?? '',
    );
    final stale =
        heartbeat == null ||
        DateTime.now().difference(heartbeat).inMinutes >= 5;
    return Card(
      color: Colors.white.withValues(alpha: .06),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Resumo da operação',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Text(
              '${dashboard['queued'] ?? 0} mensagens na fila · ${dashboard['uncertain'] ?? 0} envios para conferir',
            ),
            Text(
              '${dashboard['newInterests'] ?? 0} novos interessados · ${dashboard['waitingTeam'] ?? 0} aguardando equipe · ${dashboard['overdue'] ?? 0} retornos atrasados · ${dashboard['resolved'] ?? 0} resolvidos',
            ),
            if (stale)
              const Text(
                'Serviço de atendimento sem atualização recente. Verifique antes de ativar.',
              ),
            if (digests.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                'Último resumo: ${digests.first['day'].toString().split('T').first}',
              ),
              Text(
                '${digests.first['summary']['reminders']} cobranças · ${digests.first['summary']['payments']} pagamentos confirmados · ${digests.first['summary']['pending']} pendências',
              ),
            ],
          ],
        ),
      ),
    );
  }
}
