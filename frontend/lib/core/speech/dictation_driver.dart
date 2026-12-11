import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:speech_to_text/speech_to_text.dart';

abstract class DictationDriver {
  Future<bool> initialize({
    required void Function(String) onError,
    required void Function() onDone,
  });
  Future<void> listen(void Function(String) onWords);
  Future<void> stop();
  Future<void> cancel();
}

class DeviceDictationDriver implements DictationDriver {
  static const _finalWait = Duration(seconds: 2);
  final SpeechToText speech;
  DeviceDictationDriver({SpeechToText? speech})
    : speech = speech ?? SpeechToText();
  String localeId = 'pt-BR';
  Completer<void>? _done;
  Timer? _completionTimer;
  bool _accepting = false;
  @override
  Future<bool> initialize({
    required void Function(String) onError,
    required void Function() onDone,
  }) async {
    if (!kIsWeb &&
        ![
          TargetPlatform.android,
          TargetPlatform.iOS,
        ].contains(defaultTargetPlatform)) {
      return false;
    }
    final available = await speech.initialize(
      onError: (error) => onError(error.errorMsg),
      onStatus: (status) {
        if (!_accepting) return;
        if (status == SpeechToText.notListeningStatus) {
          _completionTimer?.cancel();
          _completionTimer = Timer(_finalWait, () {
            _accepting = false;
            if (_done?.isCompleted == false) _done!.complete();
            onDone();
          });
        }
        if (status == SpeechToText.doneStatus) {
          _completionTimer?.cancel();
          _accepting = false;
          if (_done?.isCompleted == false) _done!.complete();
          onDone();
        }
      },
      options: [SpeechToText.androidNoBluetooth],
    );
    if (available) {
      final locales = await speech.locales();
      localeId =
          locales
              .where(
                (locale) =>
                    locale.localeId.replaceAll('_', '-').toLowerCase() ==
                    'pt-br',
              )
              .firstOrNull
              ?.localeId ??
          'pt-BR';
    }
    return available;
  }

  @override
  Future<void> listen(void Function(String) onWords) async {
    _completionTimer?.cancel();
    _accepting = true;
    _done = Completer<void>();
    await speech.listen(
      onResult: (result) => onWords(result.recognizedWords),
      listenOptions: SpeechListenOptions(
        localeId: localeId,
        listenFor: const Duration(minutes: 2),
        pauseFor: const Duration(seconds: 5),
        partialResults: true,
        cancelOnError: true,
        listenMode: ListenMode.dictation,
        autoPunctuation: true,
      ),
    );
  }

  @override
  Future<void> stop() async {
    try {
      await speech.stop();
      await _done?.future.timeout(_finalWait, onTimeout: () {});
    } finally {
      _completionTimer?.cancel();
      _accepting = false;
    }
  }

  @override
  Future<void> cancel() async {
    _completionTimer?.cancel();
    _accepting = false;
    await speech.cancel();
    if (_done?.isCompleted == false) _done!.complete();
  }
}
