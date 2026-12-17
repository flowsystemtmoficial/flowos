import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flow_os/features/alinhamento/data/market_mentor.dart';
import 'package:flow_os/features/alinhamento/data/mentor_controller.dart';
import 'package:flow_os/features/alinhamento/presentation/market_mentor_launch.dart';
import 'package:flow_os/features/alinhamento/presentation/mentor_chat.dart';
import 'mentor_test.dart' show FakeMentorRepository;

class MarketMentorRepository extends FakeMentorRepository {
  String? question;
  @override
  Future<void> askStream(
    String id,
    String question,
    String requestId, {
    String? researchTopic,
    String focus = 'geral',
    String? infraKey,
    bool deepMode = false,
    List<Map<String, dynamic>>? attachments,
    required void Function(String partialText) onDelta,
  }) async {
    this.question = question;
    await super.askStream(
      id,
      question,
      requestId,
      researchTopic: researchTopic,
      focus: focus,
      infraKey: infraKey,
      deepMode: deepMode,
      attachments: attachments,
      onDelta: onDelta,
    );
  }
}

void main() {
  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({});
  });
  testWidgets('briefing valida segmento e mantém região do mercado sem consumir API', (tester) async {
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: Builder(
      builder: (context) => TextButton(onPressed: () => launchMarketMentor(context, {
        'name': 'Academias', 'details': {'geography': 'Ceará'},
      }), child: const Text('Analisar')),
    ))));
    await tester.tap(find.text('Analisar'));
    await tester.pumpAndSettle();
    expect(find.text('Academias'), findsOneWidget);
    expect(find.text('Ceará'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).first, '');
    await tester.tap(find.text('Abrir conversa'));
    await tester.pump();
    expect(find.text('Informe o mercado.'), findsOneWidget);
    await tester.tap(find.text('Voltar'));
    await tester.pumpAndSettle();
  });
  testWidgets('pergunta fica para revisão e só consome ao enviar, com contexto do mercado', (tester) async {
    tester.view.physicalSize = const Size(1200, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final repository = MarketMentorRepository();
    final controller = MentorController(repository, specialist: marketMentor)
      ..marketId = '11111111-1111-4111-8111-111111111111';
    await controller.initialise();
    final question = marketAnalysisQuestion('Academias', 'Ceará', 'CTs independentes');
    await tester.pumpWidget(ProviderScope(child: MaterialApp(home: Scaffold(body:
      ListenableBuilder(listenable: controller, builder: (_, _) => MentorChat(
        controller: controller, initialQuestion: question,
      )),
    ))));
    await tester.pumpAndSettle();
    expect(repository.asks, 0);
    expect(find.widgetWithText(TextField, question), findsOneWidget);
    await tester.tap(find.byTooltip('Enviar pergunta'));
    await tester.pumpAndSettle();
    expect(repository.asks, 1);
    expect(repository.question, contains('MERCADO_ID:11111111-1111-4111-8111-111111111111'));
    expect(repository.question, contains('Ceará'));
    await controller.select({'id': 'another-session', 'focus': 'geral'});
    expect(controller.marketId, isNull);
    await tester.pumpWidget(const SizedBox());
    controller.dispose();
  });
}
