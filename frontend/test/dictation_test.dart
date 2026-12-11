import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flow_os/core/speech/dictation_driver.dart';
import 'package:flow_os/core/speech/dictation_session.dart';
import 'package:flow_os/core/widgets/dictation_button.dart';

class FakeVoice implements DictationDriver {
  bool available = true;
  int listens = 0, cancels = 0;
  Completer<bool>? permission;
  void Function(String)? words, error;
  VoidCallback? done;
  @override
  Future<bool> initialize({
    required void Function(String) onError,
    required VoidCallback onDone,
  }) async {
    error = onError;
    done = onDone;
    return permission == null ? available : permission!.future;
  }

  @override
  Future<void> listen(void Function(String) onWords) async {
    listens++;
    words = onWords;
  }

  @override
  Future<void> stop() async {
    words?.call('última palavra');
    done?.call();
  }

  @override
  Future<void> cancel() async {
    cancels++;
  }
}

void main() {
  test(
    'parciais substituem a transcrição, preservam o texto e não duplicam palavras',
    () async {
      final voice = FakeVoice(),
          controller = TextEditingController(text: 'Plano atual');
      final session = DictationSession(voice);
      await session.start(controller);
      voice.words!('novas');
      voice.words!('novas ideias');
      voice.words!('novas ideias');
      expect(controller.text, 'Plano atual novas ideias');
      await session.stop();
      expect(controller.text, 'Plano atual última palavra');
      expect(session.activeController, isNull);
      controller.dispose();
      session.dispose();
    },
  );
  test('dita no cursor sem apagar seleção ou texto posterior', () async {
    final voice = FakeVoice(),
        controller = TextEditingController(text: 'Antes depois');
    controller.selection = const TextSelection.collapsed(offset: 5);
    final session = DictationSession(voice);
    await session.start(controller);
    voice.words!('durante');
    expect(controller.text, 'Antes durante depois');
    await session.cancel();
    controller.selection = TextSelection(
      baseOffset: 0,
      extentOffset: controller.text.length,
    );
    await session.start(controller);
    voice.words!('fim');
    expect(controller.text, 'Antes durante depois fim');
    await session.cancel();
    controller.dispose();
    session.dispose();
  });
  test(
    'edição manual encerra escuta e resultados atrasados não sobrescrevem o texto',
    () async {
      final voice = FakeVoice(),
          controller = TextEditingController(text: 'Base');
      final session = DictationSession(voice);
      await session.start(controller);
      voice.words!('falado');
      controller.text = 'Corrigi manualmente';
      await Future<void>.delayed(Duration.zero);
      voice.words!('resultado atrasado');
      expect(controller.text, 'Corrigi manualmente');
      expect(session.activeController, isNull);
      expect(voice.cancels, 1);
      controller.dispose();
      session.dispose();
    },
  );
  test(
    'fechar campo durante a permissão impede início tardio do microfone',
    () async {
      final voice = FakeVoice()..permission = Completer<bool>();
      final controller = TextEditingController();
      final session = DictationSession(voice);
      final starting = session.start(controller);
      await session.release(controller);
      controller.dispose();
      voice.permission!.complete(true);
      await starting;
      expect(voice.listens, 0);
      expect(session.activeController, isNull);
      session.dispose();
    },
  );
  test(
    'indisponibilidade e permissão negada mantêm o texto e explicam como continuar',
    () async {
      final voice = FakeVoice()..available = false;
      final controller = TextEditingController(text: 'Meu texto');
      final session = DictationSession(voice);
      String? message;
      await session.start(controller, onError: (value) => message = value);
      await Future<void>.delayed(Duration.zero);
      expect(message, contains('continuar digitando'));
      expect(controller.text, 'Meu texto');
      voice.available = true;
      await session.start(controller, onError: (value) => message = value);
      voice.error!('error_not_allowed');
      await Future<void>.delayed(Duration.zero);
      expect(message, contains('Permita o microfone'));
      expect(controller.text, 'Meu texto');
      controller.dispose();
      session.dispose();
    },
  );
  test('apenas um campo captura áudio por vez', () async {
    final voice = FakeVoice(),
        first = TextEditingController(),
        second = TextEditingController();
    final session = DictationSession(voice);
    await session.start(first);
    await session.start(second);
    voice.words!('primeiro');
    expect(first.text, 'primeiro');
    expect(second.text, isEmpty);
    expect(voice.listens, 1);
    await session.cancel();
    first.dispose();
    second.dispose();
    session.dispose();
  });
  testWidgets(
    'microfone no celular só inicia ao toque e é cancelado ao fechar o campo',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final voice = FakeVoice(),
          controller = TextEditingController(text: 'Minha ideia');
      final session = DictationSession(voice);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TextField(
              controller: controller,
              decoration: InputDecoration(
                suffixIcon: DictationButton(
                  controller: controller,
                  session: session,
                ),
              ),
            ),
          ),
        ),
      );
      expect(voice.listens, 0);
      await tester.tap(find.byIcon(Icons.mic_none));
      await tester.pump();
      voice.words!('crescer');
      await tester.pump();
      expect(controller.text, 'Minha ideia crescer');
      expect(find.byTooltip('Parar ditado'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      expect(voice.cancels, 1);
      expect(tester.takeException(), isNull);
      controller.dispose();
      session.dispose();
    },
  );
}
