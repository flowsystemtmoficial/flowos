import 'package:flow_os/features/alinhamento/data/imob_niche_io.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const json = '''```json
{"modelo_recomendado":"setup_recorrencia","justificativa":"Caixa e previsibilidade.",
 "modelos":{
  "projeto":{"setup":"R\$ 9.000"},
  "setup_recorrencia":{"setup":3000,"monthly":497,"justificativa":"Cabe no caixa."},
  "recorrencia_pura":{"monthly":797},
  "fixo_performance":{"monthly":297,"fee_percent":"5%","metric":"Vendas via canal"}}}
```''';

  test('importa os 4 modelos e monta o commercial do recomendado', () {
    final r = ImobPricingImport.parse(json);
    expect(r.models.length, 4);
    expect(r.models['projeto']!['setup'], 9000);
    expect(r.models['fixo_performance']!['fee_percent'], 5);
    final c = r.applyTo({'pricing_model': '', 'growth_goal': ''})!;
    expect(c['pricing_model'], 'setup_recorrencia');
    expect(c['setup'], 3000);
    expect(c['monthly'], 497);
    expect(c['fee_percent'], 0);
  });

  test('mesclar não sobrescreve modelo existente; substituir sim', () {
    final r = ImobPricingImport.parse(json);
    expect(r.applyTo({'pricing_model': 'projeto'}), isNull);
    expect(r.applyTo({'pricing_model': 'projeto'}, replace: true)!['pricing_model'], 'setup_recorrencia');
  });

  test('JSON sem modelos dá FormatException', () {
    expect(() => ImobPricingImport.parse('{"x":1}'), throwsFormatException);
  });

  test('prompt inclui "O QUE JÁ ESTÁ CONSTRUÍDO" só quando há contexto', () {
    final vazio = buildImobPricingPrompt(infraName: 'Infra X');
    expect(vazio.contains('O QUE JÁ ESTÁ CONSTRUÍDO'), isFalse);

    final cheio = buildImobPricingPrompt(
      infraName: 'Infra X',
      modules: 'Cardápio digital',
      sitePlans: 'Start: R\$ 297/mês',
      foundation: 'Dores: pouco giro',
      clientsRevenue: '3 clientes pagantes, MRR R\$ 1500',
    );
    expect(cheio, contains('O QUE JÁ ESTÁ CONSTRUÍDO'));
    expect(cheio, contains('Cardápio digital'));
    expect(cheio, contains('Start: R\$ 297/mês'));
    expect(cheio, contains('3 clientes pagantes'));
  });
}
