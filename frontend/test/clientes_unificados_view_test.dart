import 'package:flow_os/features/alinhamento/presentation/clientes_unificados_view.dart';
import 'package:flow_os/features/grillflow/data/grill_restaurants.dart';
import 'package:flow_os/features/imobgrowth/data/imobgrowth_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Clientes unificados: junta ImobGrowth e Growth Restaurante com MRR somado', (tester) async {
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
        {'slug': 'braga', 'nome': 'Espetinho dos Bragas', 'pagamento': 'em_dia', 'mensalidade': 70, 'vendas30d': 4, 'receita30d': 400.5},
      ],
    });

    await tester.pumpWidget(ProviderScope(
      overrides: [
        imobAdminTenantsProvider.overrideWith((ref) async => [tenant]),
        grillOperationProvider.overrideWith((ref) async => grill),
      ],
      child: MaterialApp(
        home: Scaffold(
          body: ClientesUnificadosView(onOpenUsers: (_, _) {}, onManageImob: (_) {}),
        ),
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('R\$ 170,00'), findsOneWidget, reason: 'MRR = 100 (imob) + 70 (grill)');
    expect(find.text('Assis Almeida'), findsOneWidget);
    expect(find.text('Espetinho dos Bragas'), findsOneWidget);
    expect(find.text('IMOBGROWTH'), findsOneWidget);
    expect(find.text('GROWTH RESTAURANTE'), findsOneWidget);
    expect(find.text('Usuários'), findsNWidgets(2));

    await tester.enterText(find.byType(TextField), 'braga');
    await tester.pumpAndSettle();
    expect(find.text('Assis Almeida'), findsNothing);
    expect(find.text('Espetinho dos Bragas'), findsOneWidget);
  });
}
