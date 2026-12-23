import 'package:flow_os/features/alinhamento/data/business.dart';
import 'package:flow_os/features/alinhamento/data/business_market.dart';
import 'package:flow_os/features/alinhamento/presentation/triforce_imobgrowth_niche_common.dart';
import 'package:flow_os/features/alinhamento/presentation/triforce_imobgrowth_offer_screen.dart';
import 'package:flow_os/features/alinhamento/presentation/triforce_imobgrowth_pains_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const _niche = MarketNiche(
  id: 'n1',
  name: 'Corretores',
  status: 'foco',
  painMap: MarketNichePainMap(
    pains: [
      MarketPainItem(title: 'Resposta tardia', moment: 'Fora do horário', today: 'Responde quando dá', loss: 'O lead'),
    ],
    premises: 'Leads: estimativa',
  ),
  account: MarketNicheAccount(
    monthlyOpportunities: 40,
    conversionImprovementPercent: 5,
    contributionMarginPerSale: 5000,
  ),
  solution: MarketNicheSolution(
    whatToSell: 'Atendimento com IA',
    startWithCut: 'Só leads de portal',
    trackResult: 'Tempo de resposta',
    firstConversationQuestions: ['Quantos leads chegam?'],
  ),
);

Future<void> _pump(WidgetTester tester, Widget screen, double width) async {
  tester.view.physicalSize = Size(width, 4000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final market = <String, dynamic>{
    'id': 'm1',
    'name': 'Imob',
    'details': MarketStructuredData.fromDetails(const {}).copyWith(niches: [_niche]).toDetailsFields(),
  };
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        businessMarketsProvider.overrideWith((ref) async => <String, dynamic>{'markets': [market]}),
        imobGrowthWorkspaceProvider.overrideWith((ref) async => (infraId: 'i1', marketId: 'm1')),
        businessProvider.overrideWith(
          (ref) async => BusinessData([BizInfra.fromJson({'id': 'i1', 'name': 'ImobGrowth'})], const [], const []),
        ),
      ],
      child: MaterialApp(theme: ThemeData.dark(), home: screen),
    ),
  );
  // Há animações em laço: não dá para usar pumpAndSettle.
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 500));
  }
}

void main() {
  for (final width in [390.0, 1200.0]) {
    testWidgets('Dores mostra dor, custo e conversa (${width.toInt()}px)', (tester) async {
      await _pump(tester, const TriforceImobGrowthPainsScreen(), width);
      expect(find.text('Resposta tardia'), findsOneWidget);
      expect(find.text(r'R$ 10.000 por mês'), findsOneWidget);
      expect(find.text('“Quantos leads chegam?”'), findsOneWidget);
      expect(find.text('3/3'), findsOneWidget);
      expect(find.text('Atendimento com IA'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Oferta mostra solução e piloto (${width.toInt()}px)', (tester) async {
      await _pump(tester, const TriforceImobGrowthOfferScreen(), width);
      // Solução e piloto ficam na aba interna.
      await tester.tap(find.text('Economia'));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Atendimento com IA'), findsOneWidget);
      expect(find.text('Só leads de portal'), findsOneWidget);
      expect(find.text('Tempo de resposta'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }
}
