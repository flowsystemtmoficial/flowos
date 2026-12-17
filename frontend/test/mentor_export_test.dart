import 'package:flow_os/features/alinhamento/presentation/mentor_export.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 12, 17, 14, 30);

  test('exporta em ordem, limpa o papel interno e as citações', () {
    final md = buildMentorChatMarkdown(
      title: 'Jarvis · Growth Restaurante',
      exportedAt: now,
      messages: [
        {
          'role': 'user',
          'body': '[PAPEL ATIVO: Jarvis (Infra)]\nprompt interno enorme\n\nSOLICITAÇÃO:\nFaça o raio-X',
          'created_at': DateTime.utc(2026, 12, 17, 10, 0).toIso8601String(),
        },
        {
          'role': 'assistant',
          'specialist_name': 'Jarvis · Growth Restaurante',
          'body': 'Resposta com fonte [S1] e outra [S2, S3].',
          'sources': [
            {'source': 'action:infra_criar_tarefa', 'label': '✅ Tarefa da infra criada: X'},
            {'source': 'suggestion:prompt', 'label': 'botão'},
          ],
        },
      ],
    );
    expect(md, startsWith('# Jarvis · Growth Restaurante'));
    expect(md, contains('Exportado em 17/12/2026 14:30 · 2 mensagens'));
    expect(md, contains('Faça o raio-X'));
    expect(md, isNot(contains('prompt interno')));
    expect(md, isNot(contains('[S1]')));
    expect(md, isNot(contains('[S2, S3]')));
    expect(md, contains('**Ações executadas:**\n- ✅ Tarefa da infra criada: X'));
    expect(md, isNot(contains('botão')));
    expect(md.indexOf('Faça o raio-X'), lessThan(md.indexOf('Resposta com fonte')));
  });

  test('ignora rascunho em streaming e mensagens vazias', () {
    final md = buildMentorChatMarkdown(
      title: 'Jarvis',
      exportedAt: now,
      messages: [
        {'role': 'user', 'body': 'Oi'},
        {'role': 'assistant', 'body': 'parcial…', 'streaming': true},
        {'role': 'assistant', 'body': '   '},
      ],
    );
    expect(md, contains('· 1 mensagens'));
    expect(md, isNot(contains('parcial')));
  });

  test('nome do arquivo usa slug e data', () {
    expect(mentorExportFileName('Jarvis · Growth Restaurante', now), 'jarvis_growth_restaurante_2026-12-17.md');
    expect(mentorExportFileName('···', now), 'jarvis_2026-12-17.md');
  });
}
