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

  test('gerarTemplateBrainstormingIdeacao gera estrutura completa de 7 passos com divergent, convergent, testes e 6 perguntas', () {
    final t = gerarTemplateBrainstormingIdeacao(titulo: 'Brainstorming de Aquisição');
    final nodes = t['nodes'] as List<Map<String, dynamic>>;
    final edges = t['edges'] as List<Map<String, dynamic>>;

    expect(nodes.isNotEmpty, isTrue);
    expect(edges.isNotEmpty, isTrue);

    final root = nodes.firstWhere((n) => n['isRoot'] == true);
    expect(root['text'], contains('Brainstorming de Aquisição'));

    // 1. Pensamento Divergente (Hipóteses livres)
    final divergentGroup = nodes.where((n) => n['text'].toString().contains('PENSAMENTO DIVERGENTE')).toList();
    expect(divergentGroup.isNotEmpty, isTrue, reason: 'Deve conter ramo de pensamento divergente');
    final hipoteses = nodes.where((n) => n['id'].toString().startsWith('ideia_')).toList();
    expect(hipoteses.length, greaterThanOrEqualTo(3), reason: 'Deve conter múltiplas hipóteses divergentes');

    // 2. Pensamento Convergente (Ranking)
    final convergentGroup = nodes.where((n) => n['text'].toString().contains('RANKING DE PROMISSORIDADE')).toList();
    expect(convergentGroup.isNotEmpty, isTrue, reason: 'Deve conter ramo de pensamento convergente');
    final rankingNodes = nodes.where((n) => n['id'].toString().startsWith('rank_')).toList();
    expect(rankingNodes.length, greaterThanOrEqualTo(3), reason: 'Deve ranquear da mais promissora para menos promissora');

    // 3. Testes e Resultados
    final testesNodes = nodes.where((n) => n['id'].toString().startsWith('teste_')).toList();
    expect(testesNodes.isNotEmpty, isTrue, reason: 'Deve conter ramos de teste da 1ª e 2ª ideias');

    // 4. Conclusão Lógica com as 6 Perguntas de Ouro
    final conclusaoNode = nodes.firstWhere((n) => n['id'] == 'conclusao_logica');
    final bullets = (conclusaoNode['bullets'] as List).map((b) => b.toString()).toList();
    expect(bullets.length, equals(6), reason: 'Deve conter exatamente as 6 perguntas de ouro nos bullets da conclusão');

    expect(bullets.any((txt) => txt.contains('1. O que deu mais certo?')), isTrue);
    expect(bullets.any((txt) => txt.contains('2. O que pode ser melhorado?')), isTrue);
    expect(bullets.any((txt) => txt.contains('3. O que deu errado?')), isTrue);
    expect(bullets.any((txt) => txt.contains('4. Por que deu errado?')), isTrue);
    expect(bullets.any((txt) => txt.contains('5. O que eu aprendi com isso?')), isTrue);
    expect(bullets.any((txt) => txt.contains('6. Novas oportunidades agora?')), isTrue);
  });

  test('gerarTemplateMaquinaPrimeirosClientes gera funil sequencial com metas e segmentação', () {
    final t = gerarTemplateMaquinaPrimeirosClientes(titulo: 'Máquina de Primeiros Clientes');
    final nodes = t['nodes'] as List<Map<String, dynamic>>;
    final edges = t['edges'] as List<Map<String, dynamic>>;

    expect(nodes.isNotEmpty, isTrue);
    expect(edges.isNotEmpty, isTrue);

    final nodeTexts = nodes.map((n) => n['text'].toString()).toList();
    // Funil sequencial das fotos do usuário
    expect(nodeTexts.contains('A máquina'), isTrue);
    expect(nodeTexts.contains('Lista'), isTrue);
    expect(nodeTexts.contains('Abordagem'), isTrue);
    expect(nodeTexts.contains('Resposta'), isTrue);
    expect(nodeTexts.contains('Conversa'), isTrue);
    expect(nodeTexts.contains('Reunião'), isTrue);
    expect(nodeTexts.contains('Proposta'), isTrue);

    // Meta e segmentação
    expect(nodeTexts.any((txt) => txt.contains('200 telefones')), isTrue);
    expect(nodeTexts.any((txt) => txt.contains('Clínicas odontológicas')), isTrue);

    // Arestas direcionadas para fluxo sequencial
    expect(edges.any((e) => e['arrow'] == true), isTrue);
  });

  testWidgets('editor renderiza mapa mental de Brainstorming com nós e perguntas de conclusão', (tester) async {
    final client = _FakeClient();
    final template = gerarTemplateBrainstormingIdeacao(titulo: 'Brainstorming Geral');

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
            mapId: 'brainstorm_map_1',
            api: MindMapApi.triforce,
            initialMap: {
              'title': 'Brainstorming Geral',
              'data': template,
            },
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    // Verifica renderização do título central
    expect(find.textContaining('Brainstorming Geral'), findsWidgets);
    // Verifica presença de pensamento divergente e convergente
    expect(find.textContaining('PENSAMENTO DIVERGENTE'), findsWidgets);
    expect(find.textContaining('RANKING DE PROMISSORIDADE'), findsWidgets);
  });

  testWidgets('modal do guia estratégico exibe os 7 passos de ideação e botões de templates', (tester) async {
    bool criouBrainstorm = false;

    await tester.binding.setSurfaceSize(const Size(1200, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () => mostrarMapaMentalEstrategicoModal(
                context,
                onCriarTemplateBrainstorming: () => criouBrainstorm = true,
                onCriarTemplateMaquinaClientes: () {},
              ),
              child: const Text('Abrir Modal'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Abrir Modal'));
    await tester.pumpAndSettle();

    // Rola para encontrar o bloco de Brainstorming / Ideação
    final scrollable = find.byType(Scrollable).last;
    await tester.scrollUntilVisible(
      find.textContaining('Brainstorming / Ideação'),
      300,
      scrollable: scrollable,
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Brainstorming / Ideação'), findsWidgets);
    expect(find.textContaining('Metodologia dos 7 Passos'), findsWidgets);
    expect(find.textContaining('As 6 Perguntas de Ouro da Conclusão Lógica'), findsWidgets);

    // Encontra e rola até o botão de criar brainstorming
    final btnBrainstorm = find.textContaining('Criar Template: Brainstorming Completo');
    await tester.scrollUntilVisible(btnBrainstorm, 200, scrollable: scrollable);
    await tester.pumpAndSettle();

    expect(btnBrainstorm, findsOneWidget);
    await tester.tap(btnBrainstorm);
    await tester.pumpAndSettle();

    expect(criouBrainstorm, isTrue);
  });
}
