import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flow_os/core/network/convex_client.dart';
import 'package:flow_os/features/alinhamento/data/company_map.dart';
import 'package:flow_os/features/alinhamento/presentation/company_draft.dart';
import 'package:flow_os/features/alinhamento/presentation/company_map_dialog.dart';

class FakeCompanyRepository extends CompanyRepository {
  FakeCompanyRepository() : super(ConvexClient('http://localhost'));
  CompanyRow? saved;
  @override
  Future<CompanyRow> get(String id) async => {
    'map': {'revision': 0, 'profile': {}, 'value_flow': {}},
    'summary': {'mapped': 0, 'total': 1, 'bottlenecks': 0, 'not_applicable': 0},
    'areas': [
      {
        'id': 'marketing',
        'name': 'Marketing',
        'office': 'front',
        'purpose': 'Atrair pessoas',
        'activities': [
          {'id': 'marketing_1', 'name': 'Estratégia de marca'},
        ],
      },
    ],
    'processes': [],
    'value_stages': [
      {
        'id': 'mercado',
        'name': 'Mercado',
        'purpose': 'Pessoas com necessidades',
      },
    ],
  };
  @override
  Future<void> save(String kind, String id, CompanyRow values) async {
    saved = values;
  }
}

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);
  test('edição de uma etapa preserva perfil, demais etapas e revisão', () {
    final draft = CompanyDraft('stage', {
      'revision': 3,
      'profile': {'segment': 'Academia'},
      'value_flow': {
        'marketing': {'description': 'Indicações'},
        'vendas': {'description': 'Aula experimental'},
      },
    }, 'vendas');
    expect(draft.dirty, false);
    draft.controllers['handoff']!.text = 'Recepção orienta o professor';
    expect(draft.dirty, true);
    expect(companyRow(draft.payload['profile'])['segment'], 'Academia');
    expect(
      companyRow(
        companyRow(draft.payload['value_flow'])['marketing'],
      )['description'],
      'Indicações',
    );
    expect(draft.payload['revision'], 3);
    draft.dispose();
  });
  testWidgets(
    'mapa em celular distingue exemplos da operação e salva perfil real',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final repository = FakeCompanyRepository();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [companyRepositoryProvider.overrideWithValue(repository)],
          child: MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => showDialog(
                    context: context,
                    builder: (_) => const CompanyMapDialog(
                      infrastructureId: 'infra',
                      name: 'CT fictício',
                    ),
                  ),
                  child: const Text('Abrir'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Abrir'));
      await tester.pumpAndSettle();
      expect(find.text('0/1 atividades mapeadas'), findsOneWidget);
      await tester.ensureVisible(find.text('Preencher'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Preencher'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).first, 'Academia');
      await tester.ensureVisible(find.text('Salvar mapeamento'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Salvar mapeamento'));
      await tester.pumpAndSettle();
      expect(companyRow(repository.saved!['profile'])['segment'], 'Academia');
      await tester.tap(find.text('Áreas e processos'));
      await tester.pumpAndSettle();
      expect(find.text('Estratégia de marca'), findsOneWidget);
      expect(find.textContaining('Perguntas para uma academia:'), findsNothing);
      await tester.ensureVisible(find.text('Exemplos: academia'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Exemplos: academia'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Perguntas para uma academia:'),
        findsOneWidget,
      );
      expect(
        repository.saved!['profile'].toString(),
        isNot(contains('Exemplo')),
      );
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('sair de formulário editado pede confirmação para descartar', (
    tester,
  ) async {
    final repository = FakeCompanyRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [companyRepositoryProvider.overrideWithValue(repository)],
        child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showDialog(
                  context: context,
                  builder: (_) => const CompanyMapDialog(
                    infrastructureId: 'infra',
                    name: 'CT',
                  ),
                ),
                child: const Text('Abrir'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Abrir'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Preencher'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'Alteração');
    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();
    expect(find.text('Descartar alterações?'), findsOneWidget);
    await tester.tap(find.text('Continuar editando'));
    await tester.pumpAndSettle();
    expect(find.text('Salvar mapeamento'), findsOneWidget);
    expect(repository.saved, null);
  });
}
