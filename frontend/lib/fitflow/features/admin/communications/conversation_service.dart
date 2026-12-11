import 'package:flutter/material.dart';

class ConversationService extends StatelessWidget {
  final Map<String, dynamic> conversation;
  final bool busy;
  final Future<void> Function(String, Map<String, dynamic>) mutate;
  const ConversationService({
    super.key,
    required this.conversation,
    required this.busy,
    required this.mutate,
  });
  static const labels = {
    'open': 'Em conversa',
    'new_interest': 'Novo interessado',
    'waiting_team': 'Pendência',
    'resolved': 'Resolvido',
    'left': 'Saiu',
  };
  static String status(Map<String, dynamic> conversation) =>
      conversation['departed'] == true
      ? 'left'
      : '${conversation['serviceStatus'] ?? 'open'}';
  @override
  Widget build(BuildContext context) {
    final due = DateTime.tryParse(
      '${conversation['followupDueAt']}',
    )?.toLocal();
    final overdue =
        due != null &&
        due.isBefore(DateTime.now()) &&
        conversation['serviceStatus'] != 'resolved' &&
        conversation['departed'] != true;
    final summary = '${conversation['serviceSummary'] ?? ''}';
    return ExpansionTile(
      key: ValueKey(conversation['id']),
      tilePadding: const EdgeInsets.symmetric(horizontal: 12),
      childrenPadding: EdgeInsets.zero,
      dense: true,
      title: Text(
        summary.isEmpty ? 'Detalhes do atendimento' : summary,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 12),
      ),
      subtitle: Text(
        "${labels[status(conversation)] ?? 'Em conversa'}${overdue ? ' · Retorno atrasado' : ''}",
        style: TextStyle(
          fontSize: 11,
          color: overdue ? Colors.orange : const Color(0xFF8696A0),
        ),
      ),
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          color: Colors.white.withValues(alpha: .04),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (summary.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    summary,
                    maxLines: 5,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              Text(
                'Responsável: ${conversation['assignedTo'] ?? 'Ainda não atribuído'}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              if (due != null)
                Text(
                  '${overdue ? 'Retorno atrasado' : 'Retornar até'}: ${due.day.toString().padLeft(2, '0')}/${due.month.toString().padLeft(2, '0')} às ${due.hour.toString().padLeft(2, '0')}:${due.minute.toString().padLeft(2, '0')}',
                  style: TextStyle(
                    color: overdue ? Colors.orange : const Color(0xFFBCC9CF),
                    fontSize: 12,
                  ),
                ),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  DropdownButton<String>(
                    value: labels.containsKey(status(conversation))
                        ? status(conversation)
                        : 'open',
                    items: labels.entries
                        .map(
                          (item) => DropdownMenuItem(
                            value: item.key,
                            child: Text(item.value),
                          ),
                        )
                        .toList(),
                    onChanged: busy
                        ? null
                        : (status) {
                            if (status != null) {
                              mutate(
                                'communications:updateConversationService',
                                status == 'left'
                                    ? {'departed': true}
                                    : {'status': status, 'departed': false},
                              );
                            }
                          },
                  ),
                  TextButton(
                    onPressed: busy
                        ? null
                        : () => mutate(
                            'communications:updateConversationService',
                            {'assignMe': true},
                          ),
                    child: const Text('Ficar responsável'),
                  ),
                  PopupMenuButton<int>(
                    tooltip: 'Definir prazo de retorno',
                    enabled: !busy,
                    onSelected: (hours) => mutate(
                      'communications:updateConversationService',
                      {'returnInHours': hours},
                    ),
                    itemBuilder: (_) => [
                      for (final hours in [1, 4, 24, 48])
                        PopupMenuItem(
                          value: hours,
                          child: Text('Retornar em $hours h'),
                        ),
                    ],
                    child: const Padding(
                      padding: EdgeInsets.all(8),
                      child: Text('Prazo de retorno'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
