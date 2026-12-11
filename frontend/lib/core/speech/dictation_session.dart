import 'dart:async';
import 'package:flutter/widgets.dart';
import 'dictation_driver.dart';

class DictationSession extends ChangeNotifier {
  static final shared = DictationSession(DeviceDictationDriver());
  final DictationDriver driver;
  DictationSession(this.driver);
  TextEditingController? activeController;
  bool starting = false, stopping = false;
  bool _writing = false;
  int _generation = 0;
  String _base = '', _expected = '';
  int _position = 0;
  void Function(String)? _onError;
  VoidCallback? _onChanged;

  Future<void> start(
    TextEditingController controller, {
    void Function(String)? onError,
    VoidCallback? onChanged,
  }) async {
    if (activeController != null || starting || stopping) return;
    final generation = ++_generation;
    activeController = controller;
    starting = true;
    _base = _expected = controller.text;
    _position = controller.selection.isValid
        ? controller.selection.end.clamp(0, _base.length)
        : _base.length;
    _onError = onError;
    _onChanged = onChanged;
    controller.addListener(_manualEdit);
    notifyListeners();
    try {
      final available = await driver.initialize(
        onError: _error,
        onDone: () {
          if (!starting) _finish();
        },
      );
      if (generation != _generation) return;
      if (!available) {
        _error('unavailable');
        return;
      }
      starting = false;
      notifyListeners();
      await driver.listen((words) {
        if (generation == _generation) _result(words);
      });
      if (generation != _generation) return;
      starting = false;
      notifyListeners();
    } catch (_) {
      if (generation == _generation) _error('unavailable');
    }
  }

  void _result(String words) {
    final controller = activeController;
    if (controller == null || words.trim().isEmpty) return;
    final left = _base.substring(0, _position),
        right = _base.substring(_position);
    final spoken = words.trim();
    final before =
        left.isNotEmpty &&
            !RegExp(r'\s$').hasMatch(left) &&
            !RegExp(r'^[,.;:!?)]').hasMatch(spoken)
        ? ' '
        : '';
    final after = right.isNotEmpty && !RegExp(r'^[\s,.;:!?)]').hasMatch(right)
        ? ' '
        : '';
    _expected = '$left$before$spoken$after$right';
    _writing = true;
    controller.value = TextEditingValue(
      text: _expected,
      selection: TextSelection.collapsed(
        offset: left.length + before.length + spoken.length,
      ),
    );
    _writing = false;
    _onChanged?.call();
  }

  void _manualEdit() {
    if (!_writing && activeController?.text != _expected) unawaited(cancel());
  }

  void _error(String code) {
    if (activeController == null) return;
    final callback = _onError;
    final message =
        code.contains('permission') ||
            code.contains('not-allowed') ||
            code.contains('not_allowed') ||
            code.contains('denied')
        ? 'Permita o microfone e o reconhecimento de voz nas configurações do navegador ou aparelho.'
        : code.contains('network')
        ? 'O serviço de voz precisa de conexão. Verifique a internet e tente novamente.'
        : code.contains('no-speech') ||
              code.contains('no_match') ||
              code.contains('speech_timeout')
        ? 'Não consegui ouvir a fala. Toque no microfone para tentar novamente.'
        : 'Ditado indisponível neste aparelho ou navegador. Você pode continuar digitando ou usar o microfone do teclado.';
    unawaited(cancel());
    callback?.call(message);
  }

  void _finish() {
    ++_generation;
    activeController?.removeListener(_manualEdit);
    activeController = null;
    starting = false;
    _onError = null;
    _onChanged = null;
    notifyListeners();
  }

  Future<void> stop() async {
    if (activeController == null || stopping) return;
    if (starting) {
      await cancel();
      return;
    }
    stopping = true;
    notifyListeners();
    try {
      await driver.stop();
    } catch (_) {
      /* O texto recebido permanece no campo. */
    } finally {
      stopping = false;
      _finish();
    }
  }

  Future<void> cancel() async {
    if (activeController == null) return;
    ++_generation;
    activeController?.removeListener(_manualEdit);
    activeController = null;
    starting = false;
    stopping = true;
    _onError = null;
    _onChanged = null;
    try {
      await driver.cancel();
    } catch (_) {
      /* O serviço pode já ter encerrado. */
    } finally {
      stopping = false;
      notifyListeners();
    }
  }

  Future<void> release(TextEditingController controller) async {
    if (activeController == controller) await cancel();
  }
}
