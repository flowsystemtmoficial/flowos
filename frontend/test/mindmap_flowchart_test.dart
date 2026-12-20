import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flow_os/core/network/convex_client.dart';
import 'package:flow_os/core/config/app_config.dart';
import 'package:flow_os/features/alinhamento/presentation/widgets/mapa_mental_estrategico_card.dart';
import 'package:flow_os/features/dashboard/presentation/flowos_mindmap_editor_screen.dart';
import 'package:flow_os/features/dashboard/presentation/mindmap_api.dart';

class _FakeClient extends ConvexClient {
  _FakeClient() : super('https://example.invalid');
  Map<String, dynamic>? saved;

  @override
  Future<dynamic> mutation(String apiRoute, Map<String, dynamic> args, {bool idempotent = false}) async {
    saved = jsonDecode(jsonEncode(args)) as Map<String, dynamic>;
    return true;
  }
}

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  test('gerarTemplateFluxogramaPCLR gera estrutura completa com cilindro (DB), etapas, sub-etapas e flechas direcionais', () {
    final t = gerarTemplateFluxogramaPCLR(titulo: 'Fluxograma PCLR');
    final nodes = t['nodes'] as List<Map<String, dynamic>>;
    final edges = t['edges'] as List<Map<String, dynamic>>;

    // Formas geométricas simbólicas
    final cylinderNodes = nodes.where((n) => n['shape'] == 'cylinder').toList();
    final rectangleNodes = nodes.where((n) => n['shape'] == 'rectangle').toList();
    final roundedNodes = nodes.where((n) => n['shape'] == 'rounded').toList();
    final squareNodes = nodes.where((n) => n['shape'] == 'square').toList();
    final circleNodes = nodes.where((n) => n['shape'] == 'circle').toList();

    expect(cylinderNodes.isNotEmpty, isTrue, reason: 'Deve ter nó cilíndrico para Banco de Dados');
    expect(rectangleNodes.isNotEmpty, isTrue, reason: 'Deve ter nós retangulares para Etapas do Processo');
    expect(roundedNodes.isNotEmpty, isTrue, reason: 'Deve ter nós arredondados para Sub-etapas');
    expect(squareNodes.isNotEmpty, isTrue, reason: 'Deve ter nós quadrados para Matrizes/Checklist');
    expect(circleNodes.isNotEmpty, isTrue, reason: 'Deve ter nós circulares para Camadas/Grupos');

    // Flechas direcionais
    final arrowEdges = edges.where((e) => e['arrow'] == true).toList();
    expect(arrowEdges.isNotEmpty, isTrue, reason: 'Arestas sequenciais devem possuir flecha direcional');
    expect(arrowEdges.length, equals(edges.length), reason: 'Todas as arestas do fluxograma devem apontar direção');
  });

  test('gerarTemplateTriadeAprendizado gera 3 níveis da hierarquia com triângulo e círculos e flechas direcionais', () {
    final t = gerarTemplateTriadeAprendizado(titulo: '3 Níveis do Aprendizado');
    final nodes = t['nodes'] as List<Map<String, dynamic>>;
    final edges = t['edges'] as List<Map<String, dynamic>>;

    final triangleNodes = nodes.where((n) => n['shape'] == 'triangle').toList();
    final circleNodes = nodes.where((n) => n['shape'] == 'circle').toList();

    expect(triangleNodes.length, greaterThanOrEqualTo(3), reason: 'Deve possuir 3 níveis da pirâmide com formato triangular');
    expect(circleNodes.isNotEmpty, isTrue, reason: 'Deve possuir camadas com formato circular');

    final texts = nodes.map((n) => n['text'].toString()).toList();
    expect(texts.any((txt) => txt.contains('NÍVEL 1')), isTrue);
    expect(texts.any((txt) => txt.contains('NÍVEL 2')), isTrue);
    expect(texts.any((txt) => txt.contains('NÍVEL 3')), isTrue);

    // Flechas direcionais
    expect(edges.every((e) => e['arrow'] == true), isTrue);
  });

  testWidgets('editor renderiza nós com formato de cilindro, triângulo e legenda de fluxograma', (tester) async {
    final client = _FakeClient();
    final template = gerarTemplateFluxogramaPCLR(titulo: 'Processo PCLR');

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
            mapId: 'flowchart_map_1',
            api: MindMapApi.triforce,
            initialMap: {
              'title': 'Processo PCLR',
              'data': template,
            },
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    // Verifica que os nós com cilindro e etapas foram renderizados
    expect(find.textContaining('BANCO DE DADOS'), findsWidgets);
    expect(find.textContaining('Etapa 1'), findsWidgets);

    // Verifica que a legenda de fluxo flutuante aparece no canvas
    expect(find.textContaining('Legenda'), findsWidgets);
  });
}
