import 'package:flow_os/features/alinhamento/data/bu_odisseia_ai.dart';
import 'package:flow_os/features/alinhamento/data/bu_odisseia_io.dart';
import 'package:flow_os/features/alinhamento/data/meses.dart' show AnoRegistro;
import 'package:flutter_test/flutter_test.dart';

void main() {
  const resposta = '''
Segue o plano:
```json
{
  "anos": [
    {"ano": 2027, "tema": "Forja", "direcao": "Provar o modelo",
     "trimestres": [{"tema": "Base", "papel": "construção"}, {"tema": "Tração"}],
     "meses": [{"mes": 1, "tema": "Setup", "marco": "Contrato", "revisao": "Caixa"}],
     "semanas": [{"semana": 1, "alvo": "Kickoff"}, {"semana": "2", "alvo": "Piloto"}]},
    {"ano": 2028, "tema": "Escala"}
  ]
}
```
''';

  test('importação aceita bloco ```json e conta o que veio', () {
    final imp = OdisseiaImport.fromAiText(resposta);
    expect(imp.counts, {'Anos': 2, 'Trimestres': 2, 'Meses': 1, 'Semanas': 2});
    expect(imp.anos.first['tema'], 'Forja');
    expect(imp.anos.first['semanas'].last, {'semana': 2, 'alvo': 'Piloto'});
    expect(imp.anos.last['trimestres'], isEmpty);
  });

  test('importação rejeita ano, trimestre, mês e semana inválidos', () {
    String j(String ano) => '{"anos":[{$ano}]}';
    expect(() => OdisseiaImport.fromAiText(j('"ano": 2026')), throwsFormatException);
    expect(() => OdisseiaImport.fromAiText(j('"ano": 2032')), throwsFormatException);
    expect(() => OdisseiaImport.fromAiText(j('"ano": 2027, "trimestres": [{"trimestre": 5, "tema": "x"}]')), throwsFormatException);
    expect(() => OdisseiaImport.fromAiText(j('"ano": 2027, "meses": [{"mes": 13}]')), throwsFormatException);
    expect(() => OdisseiaImport.fromAiText(j('"ano": 2027, "semanas": [{"semana": 0}]')), throwsFormatException);
    expect(() => OdisseiaImport.fromAiText('{"anos":[{"ano":2027},{"ano":2027}]}'), throwsFormatException);
    expect(() => OdisseiaImport.fromAiText('{"anos":[]}'), throwsFormatException);
    expect(() => OdisseiaImport.fromAiText('sem json'), throwsFormatException);
  });

  test('prompt da Empresa cita infras e produtos e o formato de importação', () {
    final p = buildOdisseiaBuPrompt(OdisseiaEscopo.empresa);
    expect(p, contains('NÍVEL: EMPRESA'));
    expect(p, contains('ImobGrowth'));
    expect(p, contains('Sites'));
    expect(p, contains('"anos"'));
    expect(p, contains('Ainda não há nada preenchido'));
  });

  test('prompt mostra o que já está preenchido e o nível de produto', () {
    final anos = [
      AnoRegistro({'ano': 2027, 'palavra': 'Forja', 'temasTrimestres': {'dir_ano': 'Base', '1': 'Q1'}}),
      null,
    ];
    final p = buildOdisseiaBuPrompt(OdisseiaEscopo.empresa, anos: anos);
    expect(p, contains('2027: tema="Forja" | direção="Base" | trimestres: Q1 / - / - / -'));
    const prod = OdisseiaEscopo(key: 'imobgrowth', produto: 'app', titulo: 'ImobGrowth · App');
    expect(buildOdisseiaBuPrompt(prod), contains('NÍVEL: PRODUTO'));
  });
}
