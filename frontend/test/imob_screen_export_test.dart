import 'package:flow_os/features/alinhamento/data/business.dart';
import 'package:flow_os/features/alinhamento/data/business_layers.dart';
import 'package:flow_os/features/alinhamento/data/business_market.dart';
import 'package:flow_os/features/alinhamento/data/bu_odisseia_ai.dart';
import 'package:flow_os/features/alinhamento/data/imob_niche_io.dart';
import 'package:flow_os/features/alinhamento/data/imob_screen_export.dart';
import 'package:flow_os/features/alinhamento/data/meses.dart' show AnoRegistro;
import 'package:flow_os/features/alinhamento/data/significado.dart';
import 'package:flow_os/features/alinhamento/presentation/semana_ideal_screen.dart';
import 'package:flow_os/features/imobgrowth/data/imob_plan_catalog.dart';
import 'package:flutter_test/flutter_test.dart';

/// Cada exportação em JSON precisa voltar pela importação da própria tela.
void main() {
  final infra = BizInfra.fromJson({'id': 'i1', 'name': 'ImobGrowth'});

  test('dores voltam pela importação', () {
    final niche = applyNicheJson(
      MarketNiche.createDefault(name: 'Corretores').copyWith(status: 'foco'),
      {
        'pain_map': {
          'pains': [
            {'title': 'Lead sem retorno'},
          ],
        },
      },
      kImobPainSections,
      replace: true,
    );
    final market = <String, dynamic>{
      'details': MarketStructuredData.fromDetails(const {}).copyWith(niches: [niche]).toDetailsFields(),
    };

    final doc = imobPainsExport(market, niche, label: 'ImobGrowth')!;

    expect(doc.markdown, contains('Lead sem retorno'));
    expect(ImobNicheImport.parse(doc.json, kImobPainSections).counts.values.any((v) => v > 0), isTrue);
    expect(doc.fileName(DateTime(2026, 12, 21), 'pdf'), 'corretores_dores_2026-12-21.pdf');
  });

  test('persona e marca voltam pela importação; sem cadastro não exporta', () {
    final persona = BizPersona.fromJson({'infrastructure_id': 'i1', 'name': 'Carla', 'desires': 'Vender mais'});
    final brand = BizBrand.fromJson({'infrastructure_id': 'i1', 'name': 'ImobGrowth', 'voice_tone': 'Direto'});

    final p = imobPersonaExport(infra, persona, label: 'ImobGrowth')!;
    final b = imobBrandExport(infra, brand, label: 'ImobGrowth')!;

    expect(ImobPersonaImport.parse(p.json).values['desires'], 'Vender mais');
    expect(ImobBrandImport.parse(b.json).values['voice_tone'], 'Direto');
    expect(imobPersonaExport(infra, null, label: 'ImobGrowth'), isNull);
    expect(imobBrandExport(infra, null, label: 'ImobGrowth'), isNull);
  });

  test('oferta e precificação voltam pela importação', () {
    final withData = BizInfra.fromJson({
      'id': 'i1',
      'name': 'ImobGrowth',
      'commercial': {'pricing_model': 'setup_recorrencia', 'setup': 3000, 'monthly': 497},
      'primary_kpi': {
        'unique_mechanism': {'one_liner_what': 'IA de atendimento'},
      },
    });
    final offer = BizOffer.fromJson({'infrastructure_id': 'i1', 'name': 'Oferta', 'headline': 'Venda mais', 'price': 297});

    // A folha do corretor não leva JSON; o que volta pela importação é a economia.
    final sheet = imobOfferExport(withData, [offer], label: 'ImobGrowth')!;
    final o = imobOfferEconomicsExport(withData, [offer], label: 'ImobGrowth')!;
    final price = imobPricingExport(withData, null, label: 'ImobGrowth')!;

    expect(sheet.markdown, contains('Venda mais'));
    expect(ImobMechanismOfferImport.parse(o.json).offer['headline'], 'Venda mais');
    expect(ImobPricingImport.parse(price.json).models['setup_recorrencia']!['monthly'], 497);
    expect(imobPricingExport(infra, null, label: 'ImobGrowth'), isNull);
  });

  test('camada e banco de módulos voltam pela importação', () {
    const plan = BizLayerPlan(plan: 'Centralizar os leads');
    final layer = imobLayerExport(infra, 'dados', plan, label: 'ImobGrowth')!;
    final module = BizModule.fromJson({'name': 'Atendimento', 'kind': 'ia', 'deliverables': ['Respostas']});
    final modules = imobModulesExport([module], label: 'ImobGrowth')!;

    expect(ImobLayerImport.parse(layer.json, layerId: 'dados').plan, 'Centralizar os leads');
    expect(ImobModulesImport.parse(modules.json).modules.single.name, 'Atendimento');
    expect(imobModulesExport(const [], label: 'ImobGrowth'), isNull);
  });

  test('planos do site voltam pela importação', () {
    final catalog = ImobPlanCatalog.fromJson({
      'yearlyDiscount': 0.2,
      'rows': [
        {'id': 'leads', 'label': 'Leads'},
      ],
      'plans': [
        {'id': 'essencial', 'name': 'Essencial', 'monthlyPrice': 97, 'items': {'leads': true}},
      ],
      'addons': <Object>[],
    });

    final doc = imobSitePlansExport(catalog, label: 'ImobGrowth')!;
    final back = ImobPlansImport.parse(doc.json);

    expect(back.plans.single.monthlyPrice, 97);
    expect(back.plans.single.value(back.rows.single.id), isA<ImobPlanIncluded>());
    expect(back.yearlyDiscount, 0.2);
  });

  test('odisseia volta pela importação', () {
    const ano = AnoRegistro({
      'palavra': 'Tração',
      'temasTrimestres': {'dir_ano': 'Crescer', '2': 'Vendas', 'mes_3_tema': 'Funil', 'sem_5_alvo': 'Ligar'},
    });

    final doc = imobOdisseiaExport(const [ano], anoInicial: 2027, label: 'ImobGrowth')!;
    final back = OdisseiaImport.fromAiText(doc.json);

    expect(back.counts, {'Anos': 1, 'Trimestres': 2, 'Meses': 1, 'Semanas': 1});
    expect(imobOdisseiaExport(const [null], anoInicial: 2027, label: 'ImobGrowth'), isNull);
  });

  test('semana ideal volta pela importação', () {
    const semana = SemanaIdeal([SlotIdeal(0, 'manha', null, 'Treino', 60)], 'Dia calmo', null, [], [], []);

    final doc = buildSemanaIdealExport(semana)!;
    final back = SemanaIdealImport.parse(doc.json);

    expect(back.diaIdeal, 'Dia calmo');
    expect(back.slots.single.atividade, 'Treino');
    expect(back.slots.single.minutos, 60);
  });
}
