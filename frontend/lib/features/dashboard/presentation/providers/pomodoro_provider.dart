import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum PomodoroPhase { focus, shortBreak, longBreak }

class PomodoroSession {
  final String? taskId;
  final String? taskTitle;
  final PomodoroPhase phase;
  final int remainingSeconds;
  final int phaseTotalSeconds;
  final int completedFocus;
  final bool isRunning;
  final bool justFinishedPhase;

  const PomodoroSession({
    this.taskId,
    this.taskTitle,
    this.phase = PomodoroPhase.focus,
    this.remainingSeconds = PomodoroController.focusSeconds,
    this.phaseTotalSeconds = PomodoroController.focusSeconds,
    this.completedFocus = 0,
    this.isRunning = false,
    this.justFinishedPhase = false,
  });

  double get progress {
    if (phaseTotalSeconds <= 0) return 0;
    return 1.0 - (remainingSeconds / phaseTotalSeconds);
  }

  String get mmss {
    final m = remainingSeconds ~/ 60;
    final s = remainingSeconds % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  String get phaseLabel {
    switch (phase) {
      case PomodoroPhase.focus:
        return 'FOCO';
      case PomodoroPhase.shortBreak:
        return 'PAUSA CURTA';
      case PomodoroPhase.longBreak:
        return 'PAUSA LONGA';
    }
  }

  PomodoroSession copyWith({
    String? taskId,
    String? taskTitle,
    PomodoroPhase? phase,
    int? remainingSeconds,
    int? phaseTotalSeconds,
    int? completedFocus,
    bool? isRunning,
    bool? justFinishedPhase,
    bool clearTask = false,
  }) {
    return PomodoroSession(
      taskId: clearTask ? null : (taskId ?? this.taskId),
      taskTitle: clearTask ? null : (taskTitle ?? this.taskTitle),
      phase: phase ?? this.phase,
      remainingSeconds: remainingSeconds ?? this.remainingSeconds,
      phaseTotalSeconds: phaseTotalSeconds ?? this.phaseTotalSeconds,
      completedFocus: completedFocus ?? this.completedFocus,
      isRunning: isRunning ?? this.isRunning,
      justFinishedPhase: justFinishedPhase ?? this.justFinishedPhase,
    );
  }
}

class PomodoroController extends ChangeNotifier {
  static const focusSeconds = 25 * 60;
  static const shortBreakSeconds = 5 * 60;
  static const longBreakSeconds = 15 * 60;
  static const focusesPerLongBreak = 4;

  PomodoroSession _session = const PomodoroSession();
  Timer? _timer;

  PomodoroSession get session => _session;

  void bindTask({String? taskId, String? taskTitle}) {
    _session = _session.copyWith(
      taskId: taskId,
      taskTitle: taskTitle,
      justFinishedPhase: false,
    );
    notifyListeners();
  }

  void start({String? taskId, String? taskTitle}) {
    if (taskId != null || taskTitle != null) {
      _session = _session.copyWith(
        taskId: taskId ?? _session.taskId,
        taskTitle: taskTitle ?? _session.taskTitle,
      );
    }
    if (_session.remainingSeconds <= 0) {
      _enterPhase(_session.phase, keepCompleted: true);
    }
    _session = _session.copyWith(isRunning: true, justFinishedPhase: false);
    _tickLoop();
    notifyListeners();
  }

  void pause() {
    _timer?.cancel();
    _timer = null;
    _session = _session.copyWith(isRunning: false, justFinishedPhase: false);
    notifyListeners();
  }

  void toggle() {
    if (_session.isRunning) {
      pause();
    } else {
      start();
    }
  }

  void resetPhase() {
    _timer?.cancel();
    _timer = null;
    _enterPhase(_session.phase, keepCompleted: true);
    _session = _session.copyWith(isRunning: false, justFinishedPhase: false);
    notifyListeners();
  }

  void skipToNext() {
    _timer?.cancel();
    _timer = null;
    _advancePhase(fromSkip: true);
  }

  void setFocus() => _switchPhase(PomodoroPhase.focus);
  void setShortBreak() => _switchPhase(PomodoroPhase.shortBreak);
  void setLongBreak() => _switchPhase(PomodoroPhase.longBreak);

  void clearFinishedFlag() {
    if (!_session.justFinishedPhase) return;
    _session = _session.copyWith(justFinishedPhase: false);
    notifyListeners();
  }

  void _switchPhase(PomodoroPhase phase) {
    _timer?.cancel();
    _timer = null;
    _enterPhase(phase, keepCompleted: true);
    _session = _session.copyWith(isRunning: false, justFinishedPhase: false);
    notifyListeners();
  }

  void _tickLoop() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_session.remainingSeconds <= 1) {
        _timer?.cancel();
        _timer = null;
        _advancePhase();
        return;
      }
      _session = _session.copyWith(
        remainingSeconds: _session.remainingSeconds - 1,
        justFinishedPhase: false,
      );
      notifyListeners();
    });
  }

  void _advancePhase({bool fromSkip = false}) {
    final wasFocus = _session.phase == PomodoroPhase.focus;
    var completed = _session.completedFocus;
    if (wasFocus && !fromSkip) {
      completed += 1;
    } else if (wasFocus && fromSkip) {
      // skip mid-focus does not count as completed
    }

    PomodoroPhase next;
    if (wasFocus) {
      final shouldLong = completed > 0 && completed % focusesPerLongBreak == 0;
      next = shouldLong ? PomodoroPhase.longBreak : PomodoroPhase.shortBreak;
    } else {
      next = PomodoroPhase.focus;
    }

    _session = _session.copyWith(completedFocus: completed);
    _enterPhase(next, keepCompleted: true);
    _session = _session.copyWith(
      isRunning: false,
      justFinishedPhase: !fromSkip,
    );
    notifyListeners();
  }

  void _enterPhase(PomodoroPhase phase, {required bool keepCompleted}) {
    final total = switch (phase) {
      PomodoroPhase.focus => focusSeconds,
      PomodoroPhase.shortBreak => shortBreakSeconds,
      PomodoroPhase.longBreak => longBreakSeconds,
    };
    _session = PomodoroSession(
      taskId: _session.taskId,
      taskTitle: _session.taskTitle,
      phase: phase,
      remainingSeconds: total,
      phaseTotalSeconds: total,
      completedFocus: keepCompleted ? _session.completedFocus : 0,
      isRunning: false,
      justFinishedPhase: false,
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}

final pomodoroProvider = ChangeNotifierProvider<PomodoroController>((ref) {
  return PomodoroController();
});
