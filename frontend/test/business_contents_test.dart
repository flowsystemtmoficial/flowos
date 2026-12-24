import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flow_os/features/alinhamento/data/business_contents.dart';
import 'package:flow_os/features/alinhamento/presentation/business_contents_screen.dart';
import 'package:flow_os/features/alinhamento/presentation/content_editor_dialog.dart';

void main() {
  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  test('BusinessContent modelo serializa e deserializa corretamente', () {
    final json = {
      'id': 'content_1',
      'title': 'Carrossel: IA no Atendimento',
      'objective': 'Gerar leads qualificados',
      'visual_idea': 'Prints em neon sobre fundo escuro',
      'ready_text': 'Você ainda responde seus clientes manualmente?',
      'call_to_action': 'Comente INFRA para receber o teste gratuito',
      'status': 'pronto',
      'content_type': 'imagem',
      'attachments_json': [
        {
          'storageId': 'img123.png',
          'url': 'https://api.fgaos.com.br/uploads/img123.png',
          'name': 'carrossel_capa.png',
          'size': 1024,
        }
      ],
      'revision': 2,
    };

    final content = BusinessContent.fromJson(json);
    expect(content.id, 'content_1');
    expect(content.title, 'Carrossel: IA no Atendimento');
    expect(content.objective, 'Gerar leads qualificados');
    expect(content.visualIdea, 'Prints em neon sobre fundo escuro');
    expect(content.readyText, 'Você ainda responde seus clientes manualmente?');
    expect(content.callToAction, 'Comente INFRA para receber o teste gratuito');
    expect(content.status, 'pronto');
    expect(content.contentType, 'imagem');
    expect(content.isImage, isTrue);
    expect(content.isVideo, isFalse);
    expect(content.attachments.length, 1);
    expect(content.attachments.first['name'], 'carrossel_capa.png');
    expect(content.revision, 2);
  });

  testWidgets('BusinessContentsScreen renderiza header e lista conteúdos com download', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    final content = BusinessContent(
      id: 'cnt_1',
      title: 'Post de Aquecimento B2B',
      objective: 'Atrair decisores de clínicas',
      visualIdea: 'Foto de consultório com dashboard FlowOS',
      readyText: 'Texto pronto da copy do post',
      callToAction: 'Clique no link da bio',
      status: 'pronto',
      contentType: 'imagem',
      attachments: const [
        {
          'storageId': 'mock.png',
          'url': 'https://api.fgaos.com.br/uploads/mock.png',
          'name': 'mock_criativo.png',
          'size': 2048,
        }
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          businessContentsProvider.overrideWith(
            (ref, filter) async => (contents: [content], summary: <String, dynamic>{}),
          ),
        ],
        child: const MaterialApp(
          home: Scaffold(
            body: BusinessContentsScreen(),
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('Posicionamento · Módulo de Conteúdos'), findsOneWidget);
    expect(find.text('Post de Aquecimento B2B'), findsOneWidget);
    expect(find.text('Objetivo: Atrair decisores de clínicas'), findsOneWidget);
    expect(find.text('CTA: Clique no link da bio'), findsOneWidget);
    expect(find.text('Copiar Texto'), findsOneWidget);
    expect(find.text('mock_criativo.png'), findsOneWidget);
    expect(find.text('Baixar'), findsOneWidget);
  });

  testWidgets('ContentEditorDialog renderiza campos com preenchimento', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    final content = BusinessContent(
      id: 'cnt_2',
      title: 'Reels: Bastidores da IA',
      objective: 'Humanizar a marca',
      visualIdea: 'Vídeo rápido de 15s gravando a tela do app',
      readyText: 'Legenda explicativa sobre o código',
      callToAction: 'Compartilhe com seu sócio',
      status: 'a_fazer',
      contentType: 'video',
    );

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: ContentEditorDialog(
              content: content,
            ),
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('Editar Conteúdo'), findsOneWidget);
    expect(find.text('Reels: Bastidores da IA'), findsOneWidget);
    expect(find.text('Humanizar a marca'), findsOneWidget);
    expect(find.text('Vídeo rápido de 15s gravando a tela do app'), findsOneWidget);
    expect(find.text('Compartilhe com seu sócio'), findsOneWidget);
    expect(find.text('IMAGENS & ANEXOS DO CONTEÚDO'), findsOneWidget);
  });
}
