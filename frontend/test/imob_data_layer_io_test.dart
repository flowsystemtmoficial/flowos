import 'package:flow_os/features/alinhamento/data/business_layers.dart';
import 'package:flow_os/features/alinhamento/data/imob_infra_layer_catalog.dart';
import 'package:flow_os/features/alinhamento/data/imob_niche_io.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const json = '''Aqui está:
```json
{"plano":{"texto":"Coletar leads primeiro.","responsavel":"Gabriel"},
 "itens":[
  {"tipo":"fonte","nome":"Leads do site","status":"ativo",
   "atributos":{"frequencia":"tempo real","dado_pessoal":"Sim","base_legal":"Inventada","local":"PostgreSQL"}},
  {"tipo":"integracao_crm","nome":"WhatsApp"},
  {"tipo":"invalido","nome":"Descartado"},
  {"tipo":"memoria","nome":""}
 ]}
```''';

  test('parse filtra tipos, normaliza opções e descarta inválidos', () {
    final r = ImobLayerImport.parse(json);
    expect(r.items.length, 2);
    expect(r.plan, 'Coletar leads primeiro.');
    final f = r.items.first;
    expect(f.attrs['frequencia'], 'Tempo real');
    expect(f.attrs.containsKey('base_legal'), isFalse);
    expect(f.attrs['local'], 'PostgreSQL');
    expect(r.items.last.status, 'planejado');
    expect(r.counts['Plano'], 1);
  });

  test('erro sem plano nem itens', () {
    expect(() => ImobLayerImport.parse('{"itens":[{"tipo":"x","nome":"y"}]}'), throwsFormatException);
  });

  test('mesclar não duplica e preserva plano existente', () {
    final r = ImobLayerImport.parse(json);
    const current = BizLayerPlan(
      status: 'implantada',
      plan: 'Meu plano',
      items: [BizLayerItem(id: 'a1', type: 'fonte', name: 'leads do site')],
    );
    final (plan, items) = r.applyTo(current);
    expect(plan.plan, 'Meu plano');
    expect(plan.status, 'implantada');
    expect(items.length, 2);
  });

  test('substituir preserva id e memória automática e vai para definida', () {
    final r = ImobLayerImport.parse(json);
    const current = BizLayerPlan(items: [
      BizLayerItem(id: 'a1', type: 'fonte', name: 'Leads do site'),
      BizLayerItem(id: 'm1', type: 'memoria', name: 'Auto', attrs: {'auto': '1'}),
      BizLayerItem(id: 'x', type: 'fonte', name: 'Velho'),
    ]);
    final (plan, items) = r.applyTo(current, replace: true);
    expect(plan.status, 'definida');
    expect(items.map((i) => i.id), containsAll(['a1', 'm1']));
    expect(items.any((i) => i.name == 'Velho'), isFalse);
  });

  test('prompt traz checklist e nome da infra', () {
    final p = buildImobLayerPrompt(infraName: 'ImobGrowth');
    expect(p, contains('ImobGrowth'));
    expect(p, contains('Histórico de leads e vendas'));
    expect(p, contains('integracao_crm'));
  });

  test('inteligência: usa o catálogo da camada', () {
    final r = ImobLayerImport.parse(
      '{"itens":[{"tipo":"agente","nome":"Atendente","atributos":{"papel":"Atende","fonte":"x"}},{"tipo":"fonte","nome":"Fora"}]}',
      layerId: 'inteligencia',
    );
    expect(r.items.length, 1);
    expect(r.items.first.attrs.keys, ['papel']);
    expect(r.counts.containsKey('Agente'), isTrue);
    final p = buildImobLayerPrompt(layerId: 'inteligencia', infraName: 'X');
    expect(p, contains('INTELIGÊNCIA'));
    expect(p, contains('Agentes com papel definido'));
  });

  test('todas as camadas geram prompt e importam só os tipos do catálogo', () {
    for (final id in ['dados', 'inteligencia', 'orquestracao', 'interface', 'governanca']) {
      final spec = layerSpec(id);
      final p = buildImobLayerPrompt(layerId: id, infraName: 'X');
      expect(p, contains(spec.name.toUpperCase()), reason: id);
      for (final item in spec.items) {
        expect(p, contains(item), reason: '$id: $item');
      }
      final t = layerItemTypes(id).first;
      final r = ImobLayerImport.parse(
        '{"itens":[{"tipo":"${t.id}","nome":"A"},{"tipo":"zzz","nome":"B"}]}',
        layerId: id,
      );
      expect(r.items.length, 1, reason: id);
    }
  });
}
