import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flow_os/features/alinhamento/presentation/widgets/mapa_mental_estrategico_card.dart';

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  group('gerarTemplateMapaMentalEstrategico', () {
    test('cria estrutura completa com Palavras-Chave, Perguntas Foco e TED', () {
      final template = gerarTemplateMapaMentalEstrategico(
        titulo: 'Tópico Estratégico',
      );
      final nodes = template['nodes'] as List<Map<String, dynamic>>;
      final edges = template['edges'] as List<Map<String, dynamic>>;

      // Raiz
      final root = nodes.firstWhere((n) => n['isRoot'] == true);
      expect(root['text'], 'Tópico Estratégico');

      // Ramos principais
      expect(
        nodes.any((n) => n['id'] == 'ramo_palavras_chave'),
        isTrue,
      );
      expect(
        nodes.any((n) => n['id'] == 'ramo_perguntas_foco'),
        isTrue,
      );
      expect(
        nodes.any((n) => n['id'] == 'ramo_ted'),
        isTrue,
      );

      // Subnós específicos da metodologia
      expect(
        nodes.any((n) => n['text'].toString().contains('Livros & Acervo')),
        isTrue,
      );
      expect(
        nodes.any((n) => n['text'].toString().contains('Conceitos')),
        isTrue,
      );
      expect(
        nodes.any((n) => n['text'].toString().contains('Cliente dos Sonhos')),
        isTrue,
      );
      expect(
        nodes.any((n) => n['text'].toString().contains('Otimização de Tempo')),
        isTrue,
      );
      expect(
        nodes.any((n) => n['text'].toString().contains('Preservação de Energia')),
        isTrue,
      );
      expect(
        nodes.any((n) => n['text'].toString().contains('Multiplicação de Dinheiro')),
        isTrue,
      );

      // Arestas ligando a raiz aos 3 ramos principais
      expect(
        edges.any((e) => e['from'] == 'root' && e['to'] == 'ramo_palavras_chave'),
        isTrue,
      );
      expect(
        edges.any((e) => e['from'] == 'root' && e['to'] == 'ramo_perguntas_foco'),
        isTrue,
      );
      expect(
        edges.any((e) => e['from'] == 'root' && e['to'] == 'ramo_ted'),
        isTrue,
      );
    });
  });

  group('gerarTemplateGuiaEstudoHTC', () {
    test('cria estrutura de Nível 5 do Manual de Conversão com nós e conexões', () {
      final template = gerarTemplateGuiaEstudoHTC(
        titulo: 'Manual de Conversão 💰',
      );
      final nodes = template['nodes'] as List<Map<String, dynamic>>;
      final edges = template['edges'] as List<Map<String, dynamic>>;

      // Raiz
      final root = nodes.firstWhere((n) => n['isRoot'] == true);
      expect(root['text'], 'Manual de Conversão 💰');

      // Nível 2: Tópicos Centrais
      expect(nodes.any((n) => n['id'] == 'top_mente'), isTrue);
      expect(nodes.any((n) => n['id'] == 'top_avatar'), isTrue);
      expect(nodes.any((n) => n['id'] == 'top_ofertas'), isTrue);
      expect(nodes.any((n) => n['id'] == 'top_copy'), isTrue);
      expect(nodes.any((n) => n['id'] == 'top_storytelling'), isTrue);
      expect(nodes.any((n) => n['id'] == 'top_lps'), isTrue);
      expect(nodes.any((n) => n['id'] == 'top_conteudo'), isTrue);
      expect(nodes.any((n) => n['id'] == 'top_growth'), isTrue);

      // Nível 3: Subtópicos de Copy
      expect(nodes.any((n) => n['id'] == 'sub_persuasao'), isTrue);
      expect(nodes.any((n) => n['id'] == 'sub_promessas'), isTrue);
      expect(nodes.any((n) => n['id'] == 'sub_bigidea'), isTrue);
      expect(nodes.any((n) => n['id'] == 'sub_dor_solucao'), isTrue);
      expect(nodes.any((n) => n['id'] == 'sub_mecanismo'), isTrue);

      // Nível 4: Conceitos de Persuasão
      expect(nodes.any((n) => n['text'].toString().contains('Chame Atenção 👀')), isTrue);
      expect(nodes.any((n) => n['text'].toString().contains('5 palavras persuasivas')), isTrue);
      expect(nodes.any((n) => n['text'].toString().contains('5 Pilares da Persuasão')), isTrue);
      expect(nodes.any((n) => n['text'].toString().contains('Comunicação Clara e Simples')), isTrue);

      // Conexões de arestas
      expect(edges.any((e) => e['from'] == 'root' && e['to'] == 'top_copy'), isTrue);
      expect(edges.any((e) => e['from'] == 'top_copy' && e['to'] == 'sub_persuasao'), isTrue);
      expect(edges.any((e) => e['from'] == 'sub_persuasao' && e['to'] == 'conc_atencao'), isTrue);
    });
  });

  group('MapaMentalEstrategicoCard', () {
    testWidgets('renderiza header, comparativo, lembrete, HTC, Nível 5 e callbacks', (
      tester,
    ) async {
      bool chamadoTed = false;
      bool chamadoHtc = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: MapaMentalEstrategicoCard(
                expandidoInicialmente: true,
                onCriarTemplate: () {
                  chamadoTed = true;
                },
                onCriarTemplateHTC: () {
                  chamadoHtc = true;
                },
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Textos principais e leis
      expect(find.text('Mapa Mental Estratégico x Comum'), findsOneWidget);
      expect(find.text('LEMBRE-SE'), findsOneWidget);
      expect(find.text('LEIS DO MME'), findsOneWidget);
      expect(find.textContaining('objetivo de alavancar'), findsOneWidget);
      expect(find.textContaining('obter absoluta clareza'), findsOneWidget);

      // Tabela comparativa e conceitos
      expect(find.text('Estratégico'), findsOneWidget);
      expect(find.text('Comum'), findsOneWidget);
      expect(find.text('Palavra-Chave'), findsOneWidget);
      expect(find.text('Perguntas ou Afirmações Foco'), findsOneWidget);

      // Seções HTC e Hierarquia Nível 5
      expect(find.text('Tipos de MMEs'), findsOneWidget);
      expect(find.textContaining('Guia de Estudo para consulta'), findsOneWidget);
      expect(find.text('FÓRMULA HTC'), findsOneWidget);
      expect(find.text('Hierarquia de nível 5'), findsOneWidget);
      expect(find.textContaining('EXEMPLO PRÁTICO: MANUAL DE CONVERSÃO 💰'), findsOneWidget);

      // Botões de ação imediata
      final botaoTed = find.text('⚡ Template Estratégico (TED)');
      expect(botaoTed, findsOneWidget);
      await tester.tap(botaoTed);
      await tester.pumpAndSettle();
      expect(chamadoTed, isTrue);

      final botaoHtc = find.text('📚 Guia HTC (Manual de Conversão)');
      expect(botaoHtc, findsOneWidget);
      await tester.tap(botaoHtc);
      await tester.pumpAndSettle();
      expect(chamadoHtc, isTrue);
    });
  });
}
