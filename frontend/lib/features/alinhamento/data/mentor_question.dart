import 'mentor_specialists.dart';

String buildMentorQuestion(
  String question,
  MentorSpecialist? specialist,
  String? marketId,
) {
  final full = specialist != null && specialist.systemPrompt.isNotEmpty
      ? '[ESPECIALISTA ATIVO: ${specialist.name} - ${specialist.role}]\n'
            '[DIRETRIZ DESTE ESPECIALISTA: ${specialist.systemPrompt}]\n\nPergunta do usuário: $question'
      : question;
  final contextual = marketId == null ? full : 'MERCADO_ID:$marketId\n$full';
  if (contextual.length > 3000) {
    throw Exception(
      'A pergunta ficou longa com o contexto do especialista. Reduza o texto e envie novamente.',
    );
  }
  return contextual;
}

({String? marketId, String topic}) mentorConversationContext(
  List<Map<String, dynamic>> messages,
) {
  for (final message in messages.reversed) {
    if (message['role'] != 'user') continue;
    final match = RegExp(
      r'^MERCADO_ID:([0-9a-f-]{36})',
      caseSensitive: false,
    ).firstMatch('${message['body'] ?? ''}');
    final research = message['research'];
    return (
      marketId: match?.group(1),
      topic: research is Map && research['topic'] is String
          ? research['topic']
          : '',
    );
  }
  return (marketId: null, topic: '');
}
