import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flow_os/features/alinhamento/data/business.dart';
import 'package:flow_os/features/alinhamento/presentation/business_data_source_card.dart';

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);
  testWidgets(
    'conector automático mostra evidência real sem modificar plano manual',
    (tester) async {
      final infra = BizInfra.fromJson({
        'id': 'infra',
        'name': 'Fitflow',
        'layers': {
          'dados': {'status': 'pendente', 'plan': 'Plano do usuário'},
        },
        'data_sources': [
          {
            'id': 'source',
            'app': 'fitflow',
            'organization_name': 'CT fictício',
            'state': 'ready',
            'last_sync_at': '2026-10-15T13:38:00Z',
            'record_count': 927,
            'available_sources': 24,
          },
        ],
        'layer_summary': {
          'layers': [
            {'id': 'dados', 'status': 'implantada', 'module_count': 1},
          ],
        },
      });
      expect(infra.layers['dados']!.status, 'pendente');
      expect(infra.layers['dados']!.plan, 'Plano do usuário');
      var opened = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BusinessDataSourceCard(
              source: infra.dataSources.single,
              onOpen: () => opened = true,
            ),
          ),
        ),
      );
      expect(find.text('Conector FitFlow · CT fictício'), findsOneWidget);
      expect(
        find.text('927 registros · 24 fontes disponíveis'),
        findsOneWidget,
      );
      expect(find.textContaining('Sincronizado'), findsOneWidget);
      await tester.tap(find.text('Consultar dados e sincronização'));
      expect(opened, true);
    },
  );
}
