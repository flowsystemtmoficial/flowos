import 'package:flow_os/features/alinhamento/data/imob_niche_io.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const json = '''```json
{"modulos":[
 {"nome":"Atendimento · WhatsApp","camada":"interface","tipo":"atendimento","entregaveis":["Número conectado","- Respostas rápidas"],
  "entrega":["canal.mensagens","Invalido","leads.captura"],"precisa":["cerebro.resposta"]},
 {"nome":"Cérebro IA","tipo":"ia"},
 {"nome":"ja existe","tipo":"dados"},
 {"nome":"Sem camada válida","camada":"xyz","tipo":"qualquer"},
 {"nome":""}
]}
```''';

  test('parse valida camada, tipo e capacidades e ignora existentes', () {
    final r = ImobModulesImport.parse(json, existingNames: ['Ja Existe']);
    expect(r.modules.map((m) => m.name), ['Atendimento · WhatsApp', 'Cérebro IA', 'Sem camada válida']);
    expect(r.skipped, 1);
    final a = r.modules.first;
    expect(a.layer, 'interface');
    expect(a.provides, ['canal.mensagens', 'leads.captura']);
    expect(a.deliverables, ['Número conectado', 'Respostas rápidas']);
    expect(r.modules[1].layer, 'inteligencia');
    expect(r.modules[2].kind, 'outro');
    expect(r.counts['Módulos novos'], 3);
  });

  test('toSaveJson traz product e status ativo', () {
    final m = ImobModulesImport.parse(json).modules.first.toSaveJson('imobgrowth');
    expect(m['product'], 'imobgrowth');
    expect(m['status'], 'ativo');
  });

  test('erros: sem modulos e todos já existentes', () {
    expect(() => ImobModulesImport.parse('{"x":1}'), throwsFormatException);
    expect(() => ImobModulesImport.parse('{"modulos":[{"nome":"A"}]}', existingNames: ['a']), throwsFormatException);
  });

  test('prompt lista camadas, existentes e formato', () {
    final p = buildImobModulesPrompt(
      infraName: 'ImobGrowth',
      existing: [('ImobApp', 'dados')],
      knownCapabilities: ['leads.captura'],
    );
    expect(p, contains('ImobApp (Dados)'));
    expect(p, contains('leads.captura'));
    expect(p, contains('interface (Interface)'));
    expect(p, contains('"modulos"'));
  });
}
