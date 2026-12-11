import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flow_os/core/network/convex_client.dart';
import 'package:flow_os/features/alinhamento/data/company_map.dart';
import 'package:flow_os/features/alinhamento/data/opportunity.dart';
import 'package:flow_os/features/alinhamento/presentation/opportunity_board.dart';
import 'package:flow_os/features/alinhamento/presentation/opportunity_matrix.dart';

class FakeOpportunities extends OpportunityRepository {
  FakeOpportunities() : super(ConvexClient('http://localhost'));
  List<CompanyRow> rows = [];
  CompanyRow? saved;
  @override
  Future<CompanyRow> get(String id) async => {'opportunities': rows};
  @override
  Future<CompanyRow> importProcesses(String id) async {
    if (rows.isNotEmpty) return {'created': 0, 'existing': 1};
    rows = [
      {
        'id': 'idea',
        'title': 'Follow-up',
        'state': 'rascunho',
        'source_process_id': 'process',
        'source_name': 'Retorno a interessados',
        'scores': {},
        'details': {'proposal': 'Acompanhar interessados'},
        'revision': 1,
        'rated_criteria': 0,
      },
    ];
    return {'created': 1, 'existing': 0};
  }

  @override
  Future<void> save(String id, CompanyRow values) async {
    saved = values;
    rows = [
      {
        ...values,
        'quadrant': opportunityQuadrant(companyRow(values['scores'])),
        'rated_criteria': 5,
        'total_score': 25,
      },
    ];
  }
}

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);
  test('corte 3/4 respeita os quadrantes do documento', () {
    expect(opportunityQuadrant({'impact': 4, 'revenue_proximity': 4}), 'q1');
    expect(opportunityQuadrant({'impact': 4, 'revenue_proximity': 3}), 'q2');
    expect(opportunityQuadrant({'impact': 3, 'revenue_proximity': 3}), 'q3');
    expect(opportunityQuadrant({'impact': 3, 'revenue_proximity': 4}), 'q4');
    expect(opportunityQuadrant({'impact': 5}), null);
  });
  testWidgets(
    'matriz em celular importa, mantém pendente e permite avaliar cinco critérios',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final repository = FakeOpportunities();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            opportunityRepositoryProvider.overrideWithValue(repository),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                padding: EdgeInsets.all(16),
                child: OpportunityMatrix(
                  infrastructureId: 'infra',
                  processes: [
                    {'id': 'process', 'name': 'Retorno a interessados'},
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Trazer oportunidades do mapa'));
      await tester.pumpAndSettle();
      expect(find.text('A posicionar (1)'), findsOneWidget);
      await tester.ensureVisible(find.text('Follow-up'));
      await tester.tap(find.text('Follow-up'));
      await tester.pumpAndSettle();
      expect(repository.saved, null);
      for (final key in opportunityCriteriaLabels.keys) {
        final dropdown = find.byKey(ValueKey(key));
        await tester.ensureVisible(dropdown);
        await tester.tap(dropdown);
        await tester.pumpAndSettle();
        await tester.tap(find.text('5').last);
        await tester.pumpAndSettle();
      }
      await tester.tap(find.text('Salvar avaliação'));
      await tester.pumpAndSettle();
      expect(
        companyRow(
          repository.saved!['scores'],
        ).values.every((value) => value == 5),
        true,
      );
      expect(repository.rows.single['quadrant'], 'q1');
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'matriz no PC mantém alto impacto no topo e receita alta à direita',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: OpportunityBoard(opportunities: const [], onOpen: (_) {}),
            ),
          ),
        ),
      );
      final q1 = tester.getCenter(find.text('Q1 · Atacar primeiro (0)')),
          q2 = tester.getCenter(find.text('Q2 · Otimizar (0)')),
          q3 = tester.getCenter(find.text('Q3 · Ignorar por agora (0)')),
          q4 = tester.getCenter(find.text('Q4 · Experimentar (0)'));
      expect(q1.dx, greaterThan(q2.dx));
      expect(q1.dy, lessThan(q4.dy));
      expect(q3.dx, lessThan(q4.dx));
      expect(tester.takeException(), isNull);
    },
  );
}
