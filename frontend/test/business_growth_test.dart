import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flow_os/features/alinhamento/data/business.dart';
import 'package:flow_os/features/alinhamento/data/business_growth.dart';
import 'package:flow_os/features/alinhamento/presentation/business_growth_workspace.dart';
import 'package:flow_os/features/alinhamento/presentation/business_growth_form.dart';

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);
  test(
    'caixa usa somente realizados e não mistura cancelados, previsão ou preços da proposta',
    () {
      final cash = growthCash([
        {'kind': 'entrada', 'status': 'realizado', 'amount': '30000.00'},
        {'kind': 'saida', 'status': 'realizado', 'amount': 2000},
        {'kind': 'entrada', 'status': 'previsto', 'amount': 3000},
        {'kind': 'saida', 'status': 'previsto', 'amount': 500},
        {'kind': 'entrada', 'status': 'cancelado', 'amount': 9000},
      ]);
      expect(cash, {
        'income': 30000,
        'expenses': 2000,
        'balance': 28000,
        'planned_income': 3000,
        'planned_expenses': 500,
      });
      expect(growthJourney({}, 'unknown'), isNull);
    },
  );
  testWidgets('cliente reúne jornada no celular e mapa não implica execução', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final infra = BizInfra.fromJson({
      'id': 'infra',
      'name': 'Infra fictícia',
      'client': 'Cliente fictício',
    });
    final data = BusinessData(
      [infra],
      [],
      [],
      [],
      [],
      [],
      [],
      [],
      [],
      [],
      {
        'clients': [
          {'id': 'client', 'name': 'Cliente fictício', 'status': 'prospect'},
        ],
        'journeys': [
          {
            'infrastructure_id': 'infra',
            'client_id': 'client',
            'stage': 'diagnostico',
            'execution_mode': 'planejamento',
          },
        ],
      },
    );
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(child: BizGrowthWorkspace(data: data)),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Clientes · jornada de crescimento'), findsOneWidget);
    await tester.ensureVisible(find.text('Cliente fictício'));
    await tester.tap(find.text('Cliente fictício'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Infra fictícia'));
    await tester.tap(find.text('Infra fictícia'));
    await tester.pumpAndSettle();
    expect(find.text('Diagnóstico · Em planejamento'), findsOneWidget);
    expect(find.text('Propostas e contratação'), findsOneWidget);
    expect(find.text('Criar proposta negociada'), findsOneWidget);
    expect(find.textContaining('Sem medição neste período'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'formulário impede datas inexistentes e campos obrigatórios vazios',
    (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: BizGrowthForm(
                title: 'Resultado fictício',
                action: 'saveBusinessResult',
                fields: [
                  GrowthField('period', 'Período', required: true, date: true),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Salvar'));
      await tester.pumpAndSettle();
      expect(find.text('Preencha este campo.'), findsOneWidget);
      await tester.enterText(find.byType(TextFormField), '2026-02-30');
      await tester.tap(find.text('Salvar'));
      await tester.pumpAndSettle();
      expect(find.text('Use uma data válida: AAAA-MM-DD.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
