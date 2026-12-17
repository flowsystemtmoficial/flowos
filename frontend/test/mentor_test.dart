import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flow_os/core/network/convex_client.dart';
import 'package:flow_os/features/alinhamento/data/mentor_controller.dart';
import 'package:flow_os/features/alinhamento/data/mentor_repository.dart';
import 'package:flow_os/features/alinhamento/presentation/mentor_chat.dart';
import 'package:flow_os/features/alinhamento/presentation/mentor_message.dart';
import 'package:flow_os/features/alinhamento/presentation/aln_page_widgets.dart';

class FakeMentorRepository extends MentorRepository {
  FakeMentorRepository() : super(ConvexClient('http://localhost'));
  int asks = 0;
  Completer<void>? gate;
  @override
  Future<MentorRow> status() async => {
    'enabled': true,
    'daily': asks,
    'monthly': asks,
    'dailyLimit': 20,
    'monthlyLimit': 150,
  };
  @override
  Future<List<MentorRow>> sessions() async => [];
  @override
  Future<MentorRow> create(String title, String focus) async => {
    'id': 'test-session',
    'title': title,
    'focus': focus,
  };
  // O controller envia perguntas pelo stream (SSE); o falso substitui a chamada HTTP.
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
    asks++;
    if (gate != null) await gate!.future;
  }

  @override
  Future<MentorRow> messages(String id, {String? before}) async => {
    'messages': [
      {'role': 'user', 'body': 'Minha pergunta'},
      {
        'role': 'assistant',
        'body': 'Resposta de teste',
        'sources': [],
        'coverage': [],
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
  test('nova navegação aponta para a tela do mentor no celular e PC', () {
    for (final desktop in [true, false]) {
      final destinations = AlnBottomNav.destinos(
        comeceAqui: false,
        desktop: desktop,
      );
      expect(
        destinations.singleWhere((d) => d.navIndex == AlnBottomNav.mentor).rota,
        '/alinhamento/mentor',
      );
    }
  });
  test(
    'pergunta dupla não dispara duas chamadas enquanto uma está pendente',
    () async {
      final repository = FakeMentorRepository()..gate = Completer<void>();
      final controller = MentorController(repository);
      await controller.initialise();
      final pending = controller.ask('Minha pergunta');
      await Future<void>.delayed(Duration.zero);
      await controller.ask('Outra pergunta');
      expect(repository.asks, 1);
      repository.gate!.complete();
      await pending;
      expect(controller.messages.last['body'], 'Resposta de teste');
      expect(controller.status['daily'], 1);
      controller.dispose();
    },
  );
  testWidgets(
    'chat cabe em celular estreito e permite perguntar com consumo visível',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final repository = FakeMentorRepository();
      final controller = MentorController(repository);
      await controller.initialise();
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: ListenableBuilder(
                listenable: controller,
                builder: (_, _) => MentorChat(controller: controller),
              ),
            ),
          ),
        ),
      );
      expect(find.text('0/20'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'Minhas prioridades');
      await tester.tap(find.byTooltip('Enviar pergunta'));
      await tester.pumpAndSettle();
      expect(find.text('Resposta de teste'), findsOneWidget);
      expect(tester.takeException(), isNull);
      expect(repository.asks, 1);
      await tester.pumpWidget(const SizedBox());
      controller.dispose();
    },
  );
  testWidgets(
    'resposta mostra cobertura parcial sem afirmar consulta completa',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MentorMessage(
              message: {
                'role': 'assistant',
                'body': 'Priorize seu projeto [S1].',
                'sources': [],
                'coverage': [
                  {'total': 10, 'selected': 2, 'available': true},
                ],
              },
            ),
          ),
        ),
      );
      expect(find.textContaining('Amostra de contexto'), findsOneWidget);
      expect(find.byTooltip('Copiar resposta'), findsOneWidget);
    },
  );
}
