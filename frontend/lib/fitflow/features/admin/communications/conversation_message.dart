import 'package:flutter/material.dart';
import 'connection_panel.dart';
import 'conversation_attachment.dart';

class ConversationMessage extends StatelessWidget {
  final Map<String, dynamic> message;
  final CommunicationsCall? call;
  const ConversationMessage({super.key, required this.message, this.call});

  @override
  Widget build(BuildContext context) {
    final outgoing = message['direction'] == 'out';
    final status = message['status']?.toString() ?? '';
    final interactive = message['interactive'] as Map?;
    final choices = interactive?['choices'] as List? ?? [];
    final page = (interactive?['page'] as num?)?.toInt() ?? 0;
    final buttons =
        message['displayButtons'] as List? ??
        [
          ...choices.skip(page * 2).take(2).map((choice) => choice['label']),
          if (choices.length > (page + 1) * 2) 'Mais opções',
        ];
    final sentAt = outgoing ? message['sentAt'] : null;
    final date = DateTime.tryParse(
      '${sentAt ?? message['createdAt']}',
    )?.toLocal();
    final time = date == null
        ? ''
        : '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}${sentAt == null ? '' : ':${date.second.toString().padLeft(2, '0')}'}';
    final label = const {
      'queued': 'Na fila',
      'sending': 'Enviando',
      'cancelled': 'Cancelada',
      'failed': 'Não enviada — verificar o contato',
      'uncertain': 'Envio incerto — conferir antes de reenviar',
    }[status];
    return Align(
      alignment: outgoing ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * .60 > 640
              ? 640
              : MediaQuery.sizeOf(context).width * .76,
        ),
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.fromLTRB(12, 9, 10, 6),
        decoration: BoxDecoration(
          color: outgoing ? const Color(0xFF005C4B) : const Color(0xFF202C33),
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(outgoing ? 12 : 2),
            topRight: Radius.circular(outgoing ? 2 : 12),
            bottomLeft: const Radius.circular(12),
            bottomRight: const Radius.circular(12),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: SelectableText(
                message['kind'] == 'text' ||
                        message['mediaId'] != null &&
                            '${message['body'] ?? ''}'.isNotEmpty
                    ? '${message['body'] ?? ''}'
                    : '${message['kind'] == 'audio' ? '🎙 Áudio' : '📎 Anexo'} — conferir no WhatsApp',
                style: const TextStyle(
                  color: Color(0xFFE9EDEF),
                  fontSize: 13,
                  height: 1.3,
                ),
              ),
            ),
            if (message['mediaId'] != null && call != null)
              ConversationAttachment(
                messageId: '${message['id']}',
                call: call!,
              ),
            if (buttons.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final button in buttons)
                      Chip(
                        label: Text(
                          '$button',
                          style: const TextStyle(fontSize: 11),
                        ),
                        visualDensity: VisualDensity.compact,
                      ),
                  ],
                ),
              ),
            const SizedBox(height: 5),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (label != null)
                  Flexible(
                    child: Text(
                      '$label  ',
                      style: const TextStyle(
                        fontSize: 11,
                        color: Color(0xFFBBC6CB),
                      ),
                    ),
                  ),
                Text(
                  time,
                  style: const TextStyle(
                    fontSize: 11,
                    color: Color(0xFFBBC6CB),
                  ),
                ),
                if (outgoing) ...[
                  const SizedBox(width: 4),
                  Icon(
                    status == 'read' || status == 'delivered'
                        ? Icons.done_all
                        : status == 'sent'
                        ? Icons.done
                        : status == 'uncertain' || status == 'cancelled'
                        ? Icons.error_outline
                        : Icons.schedule,
                    size: 15,
                    color: status == 'read'
                        ? const Color(0xFF53BDEB)
                        : const Color(0xFFBBC6CB),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
