import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flow_os/fitflow/features/admin/communications/infrastructure_connection_panel.dart';
import 'package:flow_os/features/alinhamento/presentation/business_data_records.dart';

void main() {
  testWidgets('aprovar conexão exige conferir o destino e uma ação explícita', (
    tester,
  ) async {
    final calls = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: InfrastructureConnectionPanel(
              call: (method, path, args) async {
                calls.add(path);
                if (path == 'fitflow:listInfrastructureConnections') return [];
                if (path == 'fitflow:previewInfrastructureConnection') {
                  return {
                    'infrastructureName': 'Infra fictícia',
                    'ownerEmail': 'dono@example.test',
                  };
                }
                return {'success': true};
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Nenhuma infraestrutura conectada.'), findsOneWidget);
    expect(find.text('Autorizar acesso aos dados deste CT'), findsNothing);
    await tester.enterText(find.byType(TextField), 'a' * 32);
    await tester.tap(find.text('Conferir destino'));
    await tester.pumpAndSettle();
    expect(find.textContaining('dono@example.test'), findsOneWidget);
    expect(calls, isNot(contains('fitflow:approveInfrastructureConnection')));
    await tester.tap(find.text('Autorizar acesso aos dados deste CT'));
    await tester.pumpAndSettle();
    expect(calls, contains('fitflow:approveInfrastructureConnection'));
    expect(find.textContaining('Conexão autorizada'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('dados financeiros mantêm unidade em centavos', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: InfrastructureDataRecords(
              rows: [
                {
                  'data': {
                    'reference_month': '2026-10',
                    'paid_amount': 8000,
                    'status': 'paid',
                    'id': 'interno',
                  },
                },
              ],
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('2026-10'));
    await tester.pumpAndSettle();
    expect(find.text('Valor recebido: R\$ 80,00'), findsOneWidget);
    expect(find.text('Situação: Pago'), findsOneWidget);
    expect(find.textContaining('interno'), findsNothing);
  });
}
