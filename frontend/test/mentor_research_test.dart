import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flow_os/features/alinhamento/data/mentor_controller.dart';
import 'package:flow_os/features/alinhamento/data/mentor_repository.dart';
import 'package:flow_os/features/alinhamento/presentation/mentor_research_controls.dart';
import 'mentor_test.dart' show FakeMentorRepository;

class ResearchRepository extends FakeMentorRepository {
  int searches = 0;
  String? publicTopic;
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
    if (researchTopic != null && researchTopic.isNotEmpty) {
      searches++;
      publicTopic = researchTopic;
    }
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

  @override
  Future<MentorRow> messages(String id, {String? before}) async => {
    'messages': [
      {
        'role': 'user',
        'body': 'Minha análise',
        'research': {'topic': 'academias Ceará'},
      },
    ],
  };
}

void main() {
  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    // O controller lê o papel salvo em SharedPreferences; sem mock a chamada nunca completa em testWidgets.
    SharedPreferences.setMockInitialValues({});
  });
  test(
    'pesquisa exige tema, só dispara ao enviar e restaura tema do histórico',
    () async {
      final repository = ResearchRepository();
      final controller = MentorController(repository);
      await controller.initialise();
      controller.researchEnabled = true;
      await controller.ask('Compare com meus dados');
      expect(repository.searches, 0);
      expect(controller.error, contains('tema público'));
      controller.researchTopic = 'academias Ceará';
      await controller.ask('Compare com meus dados');
      expect(repository.searches, 1);
      expect(repository.publicTopic, 'academias Ceará');
      await controller.select({'id': 'saved-session', 'focus': 'business'});
      expect(controller.researchEnabled, isTrue);
      expect(controller.researchTopic, 'academias Ceará');
      controller.newSession();
      expect(controller.researchEnabled, isFalse);
      expect(controller.researchTopic, isEmpty);
      controller.dispose();
    },
  );
  testWidgets('controle cabe no celular e permite editar tema sem chamar API', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final repository = ResearchRepository();
    final controller = MentorController(repository);
    await controller.initialise();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: ListenableBuilder(
              listenable: controller,
              builder: (_, _) => MentorResearchControls(controller: controller),
            ),
          ),
        ),
      ),
    );
    // O liga/desliga da pesquisa agora é o botão "Web" do chat; aqui o controller o ativa e o campo de tema aparece.
    expect(find.byType(TextField), findsNothing);
    controller.researchEnabled = true;
    controller.emit();
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextField),
      'mercado de academias no Brasil',
    );
    expect(controller.researchTopic, 'mercado de academias no Brasil');
    expect(repository.searches, 0);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    controller.dispose();
  });
}
