import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flow_os/core/network/convex_client.dart';
import 'package:flow_os/features/alinhamento/presentation/creative_journey_screen.dart';

class JourneyPdcaClient extends ConvexClient {
  JourneyPdcaClient() : super('https://example.invalid');
  final List<Map<String, dynamic>> writes = [];
  @override
  Future<dynamic> query(String route, Map<String, dynamic> args) async {
    if (route == 'alinhamento:planner')
      return {
        'planos': [
          {'_id': 'project', 'titulo': 'Plano de vendas'},
        ],
      };
    if (route == 'alinhamento:planoAgil')
      return {
        'pdcas': [
          {
            '_id': 'pdca',
            'hipotese': 'Hipótese',
            'plano': 'Plano',
            'execucao': 'Executado',
            'resultado': '20 clientes',
            'aprendizado': 'Melhor canal',
          },
        ],
      };
    throw StateError('Consulta inesperada: $route');
  }

  @override
  Future<dynamic> mutation(String route, Map<String, dynamic> args, {bool idempotent = false}) async {
    expect(route, 'alinhamento:salvarPdca');
    writes.add(Map<String, dynamic>.from(args));
    return {'id': 'pdca'};
  }
}

void main() {
  Map<String, dynamic> initial(int stage) => {
    'goal': 'Aumentar vendas',
    'goalNodeId': 'goal',
    'stage': stage,
    'ideas': [
      {
        'id': 'idea',
        'nodeId': 'node',
        'title': 'Novo canal',
        'selected': true,
        'tests': [
          {
            'id': 'test',
            'hypothesis': 'Hipótese',
            'plan': 'Plano',
            'execution': 'Executado',
            'result': '10 clientes',
            'outcome': 'positivo',
          },
        ],
      },
    ],
  };

  testWidgets('ranking and selection fit a phone and persist', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    Map<String, dynamic>? saved;
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: CreativeJourneyScreen(
          initialData: initial(2),
          nodes: const [],
          onSave: (data) async => saved = data,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.byType(CheckboxListTile));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Salvar jornada'));
    await tester.pumpAndSettle();
    expect(saved!['ideas'][0]['selected'], isFalse);
  });

  testWidgets('failed save preserves inputs and can be retried', (
    tester,
  ) async {
    var attempts = 0;
    Map<String, dynamic>? saved;
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: CreativeJourneyScreen(
          initialData: const {},
          nodes: const [],
          onSave: (data) async {
            if (++attempts == 1) throw StateError('Offline');
            saved = data;
          },
        ),
      ),
    );
    await tester.enterText(find.byType(TextFormField), 'Meta persistida');
    await tester.tap(find.byTooltip('Salvar jornada'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Não foi possível salvar'), findsOneWidget);
    expect(find.text('Meta persistida'), findsOneWidget);
    await tester.tap(find.byTooltip('Salvar jornada'));
    await tester.pumpAndSettle();
    expect(saved!['goal'], 'Meta persistida');
    expect(attempts, 2);
  });

  testWidgets('PDCA link is saved, reused and refreshes results', (
    tester,
  ) async {
    final client = JourneyPdcaClient();
    Map<String, dynamic>? saved;
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: CreativeJourneyScreen(
          initialData: initial(3),
          nodes: const [],
          client: client,
          onSave: (data) async => saved = data,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Vincular ao PDCA'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Plano de vendas'));
    await tester.pumpAndSettle();
    expect(saved!['ideas'][0]['tests'][0]['pdcaId'], 'pdca');
    expect(client.writes.single.containsKey('id'), isFalse);
    await tester.tap(find.text('Enviar ao PDCA'));
    await tester.pumpAndSettle();
    expect(client.writes.last['id'], 'pdca');
    await tester.tap(find.text('Atualizar do PDCA'));
    await tester.pumpAndSettle();
    expect(saved!['ideas'][0]['tests'][0]['result'], '20 clientes');
    expect(find.text('Resultado: 20 clientes'), findsOneWidget);
  });
}
