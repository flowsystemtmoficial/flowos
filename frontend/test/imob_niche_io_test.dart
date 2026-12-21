import 'package:flow_os/features/alinhamento/data/business_market.dart';
import 'package:flow_os/features/alinhamento/data/imob_market_map.dart';
import 'package:flow_os/features/alinhamento/data/imob_niche_io.dart';
import 'package:flow_os/features/alinhamento/data/imob_niche_map.dart';
import 'package:flow_os/features/alinhamento/data/infra_sector.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('importa vários nichos: atualiza pelo nome e cria os novos', () {
    const text = '''
Aqui está:
```json
{"nichos": [
  {"name": "Corretores", "market_data": {"num_empresas_min": "400000"}, "score": {"mercado_grande": 9, "dor_frequente": 4}},
  {"name": "Lançamentos", "description": "Plantão de vendas", "score": {"ia_fecha_gap": 5}}
]}
```''';
    final imp = ImobNichesImport.parse(text);
    final current = [
      const MarketNiche(id: 'a', name: 'corretores', status: 'foco', description: 'Meu texto'),
    ];
    expect(imp.countsAgainst(current), {'Nichos novos': 1, 'Nichos atualizados': 1});

    final next = imp.applyTo(current);
    expect(next.length, 2);
    final a = next.firstWhere((n) => n.id == 'a');
    expect(a.status, 'foco', reason: 'status e id são preservados');
    expect(a.description, 'Meu texto', reason: 'mesclar não sobrescreve');
    expect(a.marketData.numEmpresasMin, '400.000', reason: 'o modelo formata milhar');
    expect(a.score.mercadoGrande, 5, reason: 'nota limitada a 0..5');
    expect(a.score.dorFrequente, 4);
    final b = next.firstWhere((n) => n.name == 'Lançamentos');
    expect(b.description, 'Plantão de vendas');
    expect(b.status, 'ativo');
    expect(b.score.iaFechaGap, 5);
  });

  test('Market Data + Score de um nicho: mesclar vs. substituir', () {
    const niche = MarketNiche(
      id: 'n1',
      name: 'Corretores',
      marketData: MarketNicheMarketData(ltvMin: '1000'),
      score: MarketNicheScore(mercadoGrande: 2),
    );
    final imp = ImobNicheImport.parse(
      '{"market_data": {"ltv_min": "3000", "ltv_max": "9000"}, "score": {"mercado_grande": 4, "facil_encontrar": 3}}',
      kImobNicheDataSections,
    );
    expect(imp.counts['Market Data'], 2);

    final merged = imp.applyTo(niche);
    expect(merged.marketData.ltvMin, '1.000');
    expect(merged.marketData.ltvMax, '9.000');
    expect(merged.score.mercadoGrande, 2);
    expect(merged.score.facilEncontrar, 3);

    final replaced = imp.applyTo(niche, replace: true);
    expect(replaced.marketData.ltvMin, '3.000');
    expect(replaced.score.mercadoGrande, 4);
  });

  test('dores: preenche as 4 seções e preserva as etapas da operação', () {
    const niche = MarketNiche(id: 'n1', name: 'Corretores');
    final imp = ImobNicheImport.parse('''{
      "money_gap": {"problema_mais_caro": "Lead que esfria"},
      "opportunity": {"thesis": "Responder rápido vende", "value_losses": [{"title": "Demora", "business_effect": "Perde venda", "ai_investigation": "Resposta em 1 min"}]},
      "gap_analysis": {"chain_first": "Demora", "chain_second": "Lead esfria"},
      "solution": {"what_to_sell": "IA no WhatsApp", "operation_steps": [{"code": "99", "title": "X", "description": "Recebe o lead"}]}
    }''', kImobPainSections);
    final n = imp.applyTo(niche);
    expect(n.moneyGap.problemaMaisCaro, 'Lead que esfria');
    expect(n.opportunity.valueLosses.single.aiInvestigation, 'Resposta em 1 min');
    expect(n.gapAnalysis['chain_second'], 'Lead esfria');
    expect(n.solution.whatToSell, 'IA no WhatsApp');
    expect(n.solution.operationSteps.first.code, '01', reason: 'código da etapa não muda');
    expect(n.solution.operationSteps.first.description, 'Recebe o lead');
    expect(n.solution.operationSteps.length, 5);
  });

  test('foco único', () {
    final list = setImobFocus(const [
      MarketNiche(id: 'a', name: 'A', status: 'foco'),
      MarketNiche(id: 'b', name: 'B'),
      MarketNiche(id: 'c', name: 'C', status: 'arquivado'),
    ], 'b');
    expect([for (final n in list) n.status], ['ativo', 'foco', 'arquivado']);
  });

  test('persona: aceita listas e mescla', () {
    final imp = ImobPersonaImport.parse(
      '{"persona": {"name": "Carla, corretora", "objections": ["É caro", "Não tenho tempo"]}}',
    );
    expect(imp.values['objections'], 'É caro\nNão tenho tempo');
    final merged = imp.applyTo({'name': 'Minha persona'});
    expect(merged['name'], 'Minha persona');
    expect(merged['objections'], 'É caro\nNão tenho tempo');
    expect(() => ImobPersonaImport.parse('{"x": 1}'), throwsFormatException);
  });

  test('prompts trazem o nicho e o formato', () {
    const niche = MarketNiche(id: 'n', name: 'Corretores de lançamento');
    expect(buildImobNichePrompt(niche, infraName: 'ImobGrowth'), contains('Corretores de lançamento'));
    expect(buildImobNichePrompt(niche, infraName: 'ImobGrowth'), contains('"ltv_max"'));
    expect(buildImobPainsPrompt(niche, infraName: 'ImobGrowth'), contains('"problema_mais_caro"'));
    expect(buildImobNichesPrompt(infraName: 'ImobGrowth', existingNiches: ['A']), contains('- A'));
    expect(buildImobPersonaPrompt(infraName: 'ImobGrowth'), contains('"language_quotes"'));
  });

  test('marca: prompt pede a cor só quando a infra tem app', () {
    final comApp = buildImobBrandPrompt(infraName: 'ChefGrowth', currentColor: 'FF6B00');
    expect(comApp, contains('"primary_color"'));
    expect(comApp, contains('Cor atual: FF6B00'));
    expect(buildImobBrandPrompt(infraName: 'ChefGrowth'), isNot(contains('primary_color')));
  });

  test('marca: importação normaliza a cor e o nome sempre vence', () {
    final ok = ImobBrandImport.parse('{"name": "ChefGrowth", "primary_color": "#ff6b00", "voice_tone": "Novo"}');
    expect(ok.primaryColor, 'FF6B00');
    expect(ImobBrandImport.parse('{"name": "X", "primary_color": "laranja"}').primaryColor, '');

    final merged = ok.applyTo({'name': 'Antigo', 'voice_tone': 'Atual'});
    expect(merged['name'], 'ChefGrowth');
    expect(merged['voice_tone'], 'Atual');
  });

  test('prompts do Growth Restaurante usam o setor de restaurantes, sem texto imobiliário', () {
    const niche = MarketNiche(id: 'n', name: 'Pizzarias com delivery');
    const s = kRestauranteSector;
    final prompts = [
      buildImobMarketPrompt(sector: s),
      buildImobNichesPrompt(infraName: 'Growth Restaurante', sector: s),
      buildImobNichePrompt(niche, infraName: 'Growth Restaurante', sector: s),
      buildImobPainsPrompt(niche, infraName: 'Growth Restaurante', sector: s),
      buildImobNicheMapPrompt(niche, infraName: 'Growth Restaurante', sector: s),
      buildImobPersonaPrompt(infraName: 'Growth Restaurante', sector: s),
      buildImobBrandPrompt(infraName: 'Growth Restaurante', sector: s),
      buildImobPricingPrompt(infraName: 'Growth Restaurante', sector: s),
      buildImobMechanismOfferPrompt(infraName: 'Growth Restaurante', sector: s),
    ];
    for (final p in prompts) {
      expect(p, contains('restaurantes e bares'));
      expect(p.toLowerCase(), isNot(contains('imobili')));
      expect(p.toLowerCase(), isNot(contains('corretor')));
      expect(p.toLowerCase(), isNot(contains('imóve')));
      expect(p, isNot(contains('COFECI')));
    }
    // O padrão continua sendo o ImobGrowth.
    expect(buildImobMarketPrompt(), contains('mercado imobiliário brasileiro'));
  });
}
