import '../data/mentor_repository.dart';
import 'mentor_message.dart';

String _two(int n) => n.toString().padLeft(2, '0');

String _stamp(DateTime d) =>
    '${_two(d.day)}/${_two(d.month)}/${d.year} ${_two(d.hour)}:${_two(d.minute)}';

/// Converte a conversa do Jarvis em Markdown legível: tira o cabeçalho interno do papel,
/// as citações [S1] e o rascunho de resposta ainda em streaming. Ações executadas viram lista.
String buildMentorChatMarkdown({
  required String title,
  required List<MentorRow> messages,
  DateTime? exportedAt,
}) {
  final blocks = <String>[];
  for (final m in messages) {
    if (m['streaming'] == true) continue;
    final isUser = m['role'] == 'user';
    final raw = '${m['body'] ?? ''}';
    final body = (isUser ? cleanUserPromptText(raw) : cleanMentorText(raw)).trim();
    if (body.isEmpty) continue;

    final created = DateTime.tryParse('${m['created_at'] ?? ''}')?.toLocal();
    final who = isUser ? '🧑 Você' : '🤖 ${m['specialist_name'] ?? 'Jarvis'}';
    final heading = '### $who${created == null ? '' : ' · ${_stamp(created)}'}';

    final actions = !isUser
        ? ((m['sources'] as List?) ?? const [])
            .whereType<Map>()
            .where((s) => '${s['source']}'.startsWith('action:'))
            .map((s) => '- ${s['label']}')
            .toList()
        : const <String>[];
    blocks.add([
      heading,
      '',
      body,
      if (actions.isNotEmpty) ...['', '**Ações executadas:**', ...actions],
    ].join('\n'));
  }

  final header = [
    '# $title',
    '',
    'Exportado em ${_stamp((exportedAt ?? DateTime.now()))} · ${blocks.length} mensagens',
  ].join('\n');
  return '$header\n\n---\n\n${blocks.join('\n\n---\n\n')}\n';
}

/// Nome do arquivo: slug do título + data (ex.: jarvis_growth_restaurante_2026-12-17.md).
String mentorExportFileName(String title, DateTime now) {
  final slug = title
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9à-ÿ]+'), '_')
      .replaceAll(RegExp(r'^_+|_+$'), '');
  return '${slug.isEmpty ? 'jarvis' : slug}_${now.year}-${_two(now.month)}-${_two(now.day)}.md';
}
