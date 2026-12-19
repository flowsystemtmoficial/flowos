import 'package:flow_os/features/alinhamento/presentation/clientes_unificados_view.dart';
import 'package:flow_os/features/grillflow/data/grill_restaurants.dart';
import 'package:flow_os/features/imobgrowth/data/imobgrowth_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Clientes unificados: Gerenciar existe para ImobGrowth e Growth Restaurante', (tester) async {
    tester.view.physicalSize = const Size(1400, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final tenant = ImobTenant.fromJson({
      'id': 't1',
      'slug': 'assisalmeida',
      'name': 'Assis Almeida',
      'status': 'active',
      'paymentStatus': 'em_dia',
      'monthlyFee': 100,
      'planName': 'Pro',
    });
    final grill = GrillOperation.fromJson({
      'resumo': {'restaurantesTotal': 1, 'restaurantesPagantes': 1, 'mrr': 70},
      'restaurantes': [
        {
          'slug': 'braga',
          'nome': 'Espetinho dos Bragas',
          'plano': 'GrillOsPlan.pdvOnly',
          'pagamento': 'em_dia',
          'mensalidade': 70,
          'vendas30d': 4,
          'receita30d': 400.5,
        },
      ],
    });

    String? imobId;
    String? grillSlug;
    await tester.pumpWidget(ProviderScope(
      overrides: [
        imobAdminTenantsProvider.overrideWith((ref) async => [tenant]),
        grillOperationProvider.overrideWith((ref) async => grill),
      ],
      child: MaterialApp(
        home: Scaffold(
          body: ClientesUnificadosView(onManageImob: (id) => imobId = id, onManageGrill: (slug) => grillSlug = slug),
        ),
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Assis Almeida'), findsOneWidget);
    expect(find.text('Espetinho dos Bragas'), findsOneWidget);
    expect(find.text('IMOBGROWTH'), findsOneWidget);
    expect(find.text('GROWTH RESTAURANTE'), findsOneWidget);
    expect(find.text('Gerenciar'), findsNWidgets(2), reason: 'os dois produtos têm Gerenciar');
    expect(find.textContaining('PDV Básico'), findsOneWidget, reason: 'plano amigável, não o enum cru');

    // Busca filtra a carteira.
    await tester.enterText(find.byType(TextField), 'braga');
    await tester.pumpAndSettle();
    expect(find.text('Assis Almeida'), findsNothing);
    expect(find.text('Gerenciar'), findsOneWidget);

    await tester.tap(find.text('Gerenciar'));
    expect(grillSlug, 'braga');
    expect(imobId, isNull);
  });

  testWidgets('Clientes unificados: restaurante suspenso oferece Reativar', (tester) async {
    tester.view.physicalSize = const Size(1400, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final grill = GrillOperation.fromJson({
      'restaurantes': [
        {'slug': 'braga', 'nome': 'Braga', 'pagamento': 'em_dia', 'suspenso': true},
      ],
    });
    await tester.pumpWidget(ProviderScope(
      overrides: [
        imobAdminTenantsProvider.overrideWith((ref) async => <ImobTenant>[]),
        grillOperationProvider.overrideWith((ref) async => grill),
      ],
      child: MaterialApp(
        home: Scaffold(body: ClientesUnificadosView(onManageImob: (_) {}, onManageGrill: (_) {})),
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Reativar'), findsOneWidget);
    expect(find.text('Suspender'), findsNothing);
  });

  test('GrillRestaurantDetail.fromJson lê cobrança, marca e planos', () {
    final d = GrillRestaurantDetail.fromJson({
      'slug': 'braga',
      'nome': 'Braga',
      'status': 'suspended',
      'planEnum': 'GrillOsPlan.allAccess',
      'acessoAte': '2027-01-31T02:59:59.000Z',
      'loginEmail': 'dono@braga.com',
      'primaryColor': '#112233',
      'billing': {'monthlyFee': 55.5, 'billingDay': 10, 'notes': 'negociado', 'paymentOverride': 'em_dia'},
      'planOptions': [
        {'key': 'basic', 'value': 'GrillOsPlan.pdvOnly', 'price': 70},
        {'key': 'premium', 'value': 'GrillOsPlan.allAccess', 'price': 99.9},
      ],
    });
    expect(d.suspended, isTrue);
    expect(d.monthlyFee, 55.5);
    expect(d.setupFee, isNull, reason: 'sem valor = usa a tabela');
    expect(d.billingDay, 10);
    expect(d.paymentOverride, 'em_dia');
    expect(d.planOptions.map((p) => p.label), ['PDV Básico', 'All Access']);
    expect(grillPlanLabel(d.planEnum), 'All Access');
  });
}
