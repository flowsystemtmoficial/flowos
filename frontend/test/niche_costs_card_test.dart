import 'package:flow_os/features/alinhamento/data/business_market.dart';
import 'package:flow_os/features/alinhamento/presentation/triforce_imobgrowth_niche_economics.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('mostra os totais por cliente e os itens do nicho', (tester) async {
    const niche = MarketNiche(
      id: 'n1',
      name: 'Academias de Artes Marciais',
      costs: MarketNicheCosts([
        MarketCostItem(id: '1', category: 'Equipe', name: 'Suporte', amount: 25),
        MarketCostItem(id: '2', category: 'Marketing', name: 'Aquisição', amount: 400, recurrence: 'unico'),
      ]),
    );
    var openedFinance = false;

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: NicheCostsCard(niche: niche, onEdit: () {}, onOpenFinance: () => openedFinance = true),
      ),
    ));

    expect(find.text('Mensal por cliente'), findsOneWidget);
    expect(find.text('Único por cliente'), findsOneWidget);
    expect(find.text('Suporte · Equipe'), findsOneWidget);
    expect(find.text('Aquisição · Marketing'), findsOneWidget);
    expect(find.textContaining('/mês'), findsOneWidget);

    await tester.tap(find.text('Ver no Financeiro'));
    expect(openedFinance, isTrue);
  });
}
