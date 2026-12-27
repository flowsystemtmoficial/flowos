import 'package:flow_os/features/alinhamento/presentation/infra_jarvis_screen.dart';
import 'package:flow_os/features/alinhamento/presentation/infra_workspace_config.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final prompt = infraJarvisSpecialist(InfraWorkspaceConfig.imobgrowth).systemPrompt;

  test('prompt orienta o Jarvis a usar o portfólio e a aceitar decisões do dono', () {
    expect(prompt, contains('Portfólio do ecossistema FlowOS'));
    expect(prompt, contains('DECISÕES DO DONO'));
    expect(prompt, contains('NÃO repita a objeção'));
    expect(prompt, contains('não verificado'));
  });

  test('prompt + cabeçalho + 3.000 caracteres do usuário cabem no limite do servidor (12.000)', () {
    // O app prefixa "[PAPEL ATIVO: ...]" + prompt + "SOLICITAÇÃO:" à pergunta; o servidor recusa acima de 12.000
    // (MAX_QUESTION_CHARS em servidor/src/mentor/service.js).
    const headerAndLabels = 200;
    expect(prompt.length + headerAndLabels + 3000, lessThan(12000));
  });
}
