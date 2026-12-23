import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flow_os/core/network/convex_client.dart';
import 'package:flow_os/core/config/app_config.dart';
import 'package:flow_os/features/dashboard/presentation/flowos_mindmap_editor_screen.dart';
import 'package:flow_os/features/dashboard/presentation/mindmap_api.dart';

class RecordingMindMapClient extends ConvexClient {
  RecordingMindMapClient() : super('https://example.invalid');
  Map<String, dynamic>? saved;
  String? route;

  @override
  Future<dynamic> mutation(String apiRoute, Map<String, dynamic> args, {bool idempotent = false}) async {
    route = apiRoute;
    saved = jsonDecode(jsonEncode(args)) as Map<String, dynamic>;
    return true;
  }
}

void main() {
  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    GoogleFonts.config.allowRuntimeFetching = false;
  });
  Future<RecordingMindMapClient> openEditor(WidgetTester tester) async {
    final client = RecordingMindMapClient();
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          convexClientProvider.overrideWithValue(client),
          appConfigProvider.overrideWith(
            (ref) => const AppConfig(
              flavor: Flavor.alinhamento,
              appName: 'Triforce',
              initialRoute: '/',
              primaryColor: Colors.purple,
            ),
          ),
        ],
        child: MaterialApp(
          theme: ThemeData.dark(),
          home: FlowOSMindMapEditorScreen(
            mapId: 'map',
            api: MindMapApi.triforce,
            initialMap: {
              'title': 'Skill',
              'data': {
                'nodes': [
                  {
                    'id': 'root',
                    'text': 'Skill',
                    'isRoot': true,
                    'x': 0.0,
                    'y': 0.0,
                  },
                  {'id': 'a', 'text': 'Alpha', 'x': 300.0, 'y': -100.0},
                  {'id': 'b', 'text': 'Beta', 'x': 300.0, 'y': 100.0},
                ],
                'edges': [
                  {'from': 'root', 'to': 'a'},
                  {'from': 'root', 'to': 'b'},
                ],
                'tools': {
                  'annotations': [
                    {
                      'id': 'summary',
                      'type': 'summary',
                      'text': 'Key ideas',
                      'nodeIds': ['a', 'b'],
                    },
                  ],
                },
              },
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return client;
  }

  testWidgets('creative journey saves its goal into the map and reopens', (
    tester,
  ) async {
    final client = await openEditor(tester);
    await tester.tap(find.byTooltip('Estruturas e estudo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ideação → Aplicação'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), 'Meta da jornada');
    await tester.tap(find.byTooltip('Salvar jornada'));
    await tester.pumpAndSettle();
    expect(
      client.saved!['data']['tools']['creative']['goal'],
      'Meta da jornada',
    );
    expect(
      (client.saved!['data']['nodes'] as List).any(
        (n) => n['text'] == 'Meta da jornada',
      ),
      isTrue,
    );
    expect(client.saved!['data']['tools']['annotations'], hasLength(1));
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Estruturas e estudo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ideação → Aplicação'));
    await tester.pumpAndSettle();
    expect(find.text('Meta da jornada'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
  });

  testWidgets('editor toolbar fits a phone screen', (tester) async {
    await openEditor(tester);
    await tester.binding.setSurfaceSize(const Size(390, 844));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byTooltip('Estruturas e estudo'), findsOneWidget);
    expect(find.byTooltip('Exportar'), findsOneWidget);
  });

  testWidgets('layout and annotations survive saving and undo', (tester) async {
    final client = await openEditor(tester);
    expect(find.text('Resumo: Key ideas'), findsOneWidget);
    await tester.tap(find.byTooltip('Estruturas e estudo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Layout: Tabela'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(client.route, 'aln_mind_maps:update');
    expect(client.saved!['data']['tools']['layout'], 'table');
    expect(client.saved!['data']['tools']['annotations'], hasLength(1));
    await tester.tap(find.byTooltip('Desfazer (Ctrl+Z)'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(client.saved!['data']['tools']['layout'], isNull);
    expect(find.text('Resumo: Key ideas'), findsOneWidget);
  });

  testWidgets('creates and persists a named boundary around selected ideas', (
    tester,
  ) async {
    final client = await openEditor(tester);
    await tester.tap(find.text('Alpha'));
    await tester.pump();
    await tester.tap(find.byTooltip('Estruturas e estudo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Criar limite de tópicos'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Fundamentos');
    await tester.tap(find.text('Continuar'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('Grupo: Fundamentos'), findsOneWidget);
    final annotations = client.saved!['data']['tools']['annotations'] as List;
    expect(annotations.last['nodeIds'], ['a']);
    expect(annotations.last['type'], 'boundary');
  });

  testWidgets('study isolates a topic and saves mastery before advancing', (
    tester,
  ) async {
    final client = await openEditor(tester);
    await tester.tap(find.byTooltip('Estruturas e estudo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Estudar um tópico por vez'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Alpha'));
    await tester.pumpAndSettle();
    expect(find.text('Foco: Alpha'), findsOneWidget);
    expect(find.text('Beta'), findsNothing);
    await tester.tap(find.text('Dominei · próximo'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('Foco: Beta'), findsOneWidget);
    final nodes = client.saved!['data']['nodes'] as List;
    expect(nodes.firstWhere((n) => n['id'] == 'a')['mastered'], isTrue);
    await tester.tap(find.text('Ver mapa completo'));
    await tester.pumpAndSettle();
    expect(find.text('Alpha'), findsOneWidget);
    expect(find.text('Beta'), findsOneWidget);
  });

  testWidgets('persists and displays information on connection edge lines', (
    tester,
  ) async {
    final client = await openEditor(tester);
    await tester.tap(find.text('Alpha'));
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Editar detalhes do nó'));
    await tester.pumpAndSettle();

    expect(find.text('Texto / Número no meio da linha'), findsOneWidget);
    await tester.tap(find.widgetWithText(InkWell, '5%'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Salvar'));
    await tester.pumpAndSettle();

    expect(find.text('5%'), findsOneWidget);

    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();

    final edges = client.saved!['data']['edges'] as List;
    final edgeToAlpha = edges.firstWhere((e) => e['to'] == 'a');
    expect(edgeToAlpha['label'], '5%');
  });

  testWidgets('floating toolbar appears on node selection and toggles bold and scale', (
    tester,
  ) async {
    final client = await openEditor(tester);
    await tester.tap(find.text('Alpha'));
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();

    // Floating toolbar deve aparecer com opções de edição rápida
    expect(find.byTooltip('Negrito (B)'), findsOneWidget);
    expect(find.byTooltip('Aumentar tamanho'), findsOneWidget);
    expect(find.byTooltip('Quadro com Tema (Seção)'), findsOneWidget);

    // Alterna negrito
    await tester.tap(find.byTooltip('Negrito (B)'));
    await tester.pumpAndSettle();

    // Aumenta tamanho
    await tester.tap(find.byTooltip('Aumentar tamanho'));
    await tester.pumpAndSettle();

    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();

    final nodes = client.saved!['data']['nodes'] as List;
    final alpha = nodes.firstWhere((n) => n['id'] == 'a');
    expect(alpha['bold'], isTrue);
    expect(alpha['scale'], 1.1);
  });

  testWidgets('deleting intermediate node automatically splices children to previous parent', (
    tester,
  ) async {
    final client = RecordingMindMapClient();
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    // Cenário: root -> mid -> leaf
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          convexClientProvider.overrideWithValue(client),
          appConfigProvider.overrideWith(
            (ref) => const AppConfig(
              flavor: Flavor.alinhamento,
              appName: 'Triforce',
              initialRoute: '/',
              primaryColor: Colors.purple,
            ),
          ),
        ],
        child: MaterialApp(
          theme: ThemeData.dark(),
          home: FlowOSMindMapEditorScreen(
            mapId: 'map',
            api: MindMapApi.triforce,
            initialMap: {
              'title': 'Splice Test',
              'data': {
                'nodes': [
                  {'id': 'root', 'text': 'Origem', 'isRoot': true, 'x': 0.0, 'y': 0.0},
                  {'id': 'mid', 'text': 'Intermediario', 'x': 250.0, 'y': 0.0},
                  {'id': 'leaf', 'text': 'Filho Final', 'x': 500.0, 'y': 0.0},
                ],
                'edges': [
                  {'from': 'root', 'to': 'mid', 'label': 'Etapa 1'},
                  {'from': 'mid', 'to': 'leaf', 'label': 'Etapa 2'},
                ],
              },
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Seleciona o nó intermediário
    await tester.tap(find.text('Intermediario'));
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();

    // Clica no botão de excluir da floating toolbar
    await tester.tap(find.byTooltip('Excluir nó (emendar conexões)'));
    await tester.pumpAndSettle();

    // Verifica que o nó 'Intermediario' sumiu da tela
    expect(find.text('Intermediario'), findsNothing);
    // Mas o 'Filho Final' continua existindo!
    expect(find.text('Filho Final'), findsOneWidget);

    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();

    final nodes = client.saved!['data']['nodes'] as List;
    expect(nodes.any((n) => n['id'] == 'mid'), isFalse);
    expect(nodes.any((n) => n['id'] == 'leaf'), isTrue);

    // Assegura que agora existe a aresta emendada: root -> leaf!
    final edges = client.saved!['data']['edges'] as List;
    final splicedEdge = edges.firstWhere((e) => e['from'] == 'root' && e['to'] == 'leaf');
    expect(splicedEdge, isNotNull);
    expect(splicedEdge['label'], 'Etapa 2');
  });
}

