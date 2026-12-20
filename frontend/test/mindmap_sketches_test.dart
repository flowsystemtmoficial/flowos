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

  test('gerarTemplateSketchCicloGanhos gera estrutura cíclica de ganhos com fundo sketch_dots', () {
    final t = gerarTemplateSketchCicloGanhos(titulo: 'Ciclo de Ganhos');
    expect(t['background']['type'], 'sketch_dots');
    final nodes = t['nodes'] as List<Map<String, dynamic>>;
    final edges = t['edges'] as List<Map<String, dynamic>>;

    final texts = nodes.map((n) => n['text'].toString()).toList();
    expect(texts, contains('COMEÇA A PENSAR EM GANHOS'));
    expect(texts, contains('ENXERGA CADA VEZ MAIS GANHOS'));
    expect(texts, contains('CRIA CADA VEZ MAIS GANHOS'));
    expect(texts, contains('MAIS FELIZ E LIVRE SERÁ'));

    // Verifica que as arestas conectam o ciclo
    expect(edges.any((e) => e['from'] == 'ciclo_1' && e['to'] == 'ciclo_2'), isTrue);
    expect(edges.any((e) => e['from'] == 'ciclo_2' && e['to'] == 'ciclo_3'), isTrue);
    expect(edges.any((e) => e['from'] == 'ciclo_3' && e['to'] == 'ciclo_4'), isTrue);
    expect(edges.any((e) => e['from'] == 'ciclo_4' && e['to'] == 'ciclo_1'), isTrue);
  });

  test('gerarTemplateSketchLacuna gera eixo vertical, dores da lacuna e mindset', () {
    final t = gerarTemplateSketchLacuna(titulo: 'A Lacuna');
    expect(t['background']['type'], 'sketch_dots');
    final nodes = t['nodes'] as List<Map<String, dynamic>>;
    final edges = t['edges'] as List<Map<String, dynamic>>;

    final texts = nodes.map((n) => n['text'].toString()).toList();
    expect(texts.any((txt) => txt.contains('INÍCIO')), isTrue);
    expect(texts.any((txt) => txt.contains('CONQUISTADO')), isTrue);
    expect(texts.any((txt) => txt.contains('IDEAL')), isTrue);
    expect(texts.any((txt) => txt.contains('FOCO NA FALHA')), isTrue);
    expect(texts.any((txt) => txt.contains('FRUSTRAÇÃO')), isTrue);
    expect(texts.any((txt) => txt.contains('AUTOCOBRANÇA')), isTrue);
    expect(texts.any((txt) => txt.contains('DESMOTIVAÇÃO')), isTrue);
    expect(texts.any((txt) => txt.contains('BAIXA AUTO-ESTIMA')), isTrue);
    expect(texts.any((txt) => txt.contains('SEU MINDSET')), isTrue);

    // Conexões de mensuração de progresso
    expect(edges.any((e) => e['from'] == 'lacuna_inicio' && e['to'] == 'lacuna_conquistado'), isTrue);
    expect(edges.any((e) => e['from'] == 'lacuna_conquistado' && e['to'] == 'lacuna_ideal'), isTrue);
  });

  testWidgets('editor abre template de sketch com fundo sketch_dots e contraste escuro', (tester) async {
    final client = _FakeClient();
    final template = gerarTemplateSketchCicloGanhos(titulo: 'Meu Ciclo');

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
            mapId: 'sketch_map_1',
            api: MindMapApi.triforce,
            initialMap: {
              'title': 'Meu Ciclo',
              'data': template,
            },
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    // Nós do ciclo renderizados
    expect(find.text('COMEÇA A PENSAR EM GANHOS'), findsOneWidget);
    expect(find.text('ENXERGA CADA VEZ MAIS GANHOS'), findsOneWidget);
    expect(find.text('CRIA CADA VEZ MAIS GANHOS'), findsOneWidget);
    expect(find.text('MAIS FELIZ E LIVRE SERÁ'), findsOneWidget);

    // O texto em nó amarelo (#FACC15) usa texto escuro para contraste
    final textWidget = tester.widget<Text>(find.text('COMEÇA A PENSAR EM GANHOS'));
    expect(textWidget.style?.color, const Color(0xFF0F172A));
  });
}
