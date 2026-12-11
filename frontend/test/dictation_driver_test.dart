import 'package:flutter_test/flutter_test.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:flow_os/core/speech/dictation_driver.dart';

class FakeSpeechEngine extends Fake implements SpeechToText {
  SpeechStatusListener? status;
  SpeechListenOptions? options;
  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName == #initialize) {
      status = invocation.namedArguments[#onStatus] as SpeechStatusListener?;
      return Future<bool>.value(true);
    }
    if (invocation.memberName == #locales) {
      return Future<List<LocaleName>>.value([
        LocaleName('pt_BR', 'Português brasileiro'),
      ]);
    }
    if (invocation.memberName == #listen) {
      options =
          invocation.namedArguments[#listenOptions] as SpeechListenOptions?;
      return Future<void>.value();
    }
    if (invocation.memberName == #cancel || invocation.memberName == #stop) {
      return Future<void>.value();
    }
    return super.noSuchMethod(invocation);
  }
}

void main() {
  testWidgets(
    'fim sem evento final recupera o botão e timer cancelado não encerra a próxima sessão',
    (tester) async {
      final engine = FakeSpeechEngine(),
          driver = DeviceDictationDriver(speech: engine);
      int completions = 0;
      await driver.initialize(onError: (_) {}, onDone: () => completions++);
      await driver.listen((_) {});
      expect(engine.options?.localeId, 'pt_BR');
      engine.status!(SpeechToText.notListeningStatus);
      expect(completions, 0);
      await tester.pump(const Duration(seconds: 2));
      expect(completions, 1);
      await driver.listen((_) {});
      engine.status!(SpeechToText.notListeningStatus);
      await driver.cancel();
      await driver.listen((_) {});
      await tester.pump(const Duration(seconds: 3));
      expect(completions, 1);
      engine.status!(SpeechToText.doneStatus);
      expect(completions, 2);
      await driver.cancel();
    },
  );
  testWidgets('resultado final antes do prazo encerra uma única vez', (
    tester,
  ) async {
    final engine = FakeSpeechEngine(),
        driver = DeviceDictationDriver(speech: engine);
    int completions = 0;
    await driver.initialize(onError: (_) {}, onDone: () => completions++);
    await driver.listen((_) {});
    engine.status!(SpeechToText.notListeningStatus);
    await tester.pump(const Duration(seconds: 1));
    engine.status!(SpeechToText.doneStatus);
    await tester.pump(const Duration(seconds: 3));
    expect(completions, 1);
    await driver.cancel();
  });
}
