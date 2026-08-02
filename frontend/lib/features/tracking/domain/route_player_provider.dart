import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class RoutePlayerState {
  final int currentIndex;
  final bool isPlaying;
  final double playbackSpeed;

  const RoutePlayerState({
    required this.currentIndex,
    required this.isPlaying,
    required this.playbackSpeed,
  });

  RoutePlayerState copyWith({
    int? currentIndex,
    bool? isPlaying,
    double? playbackSpeed,
  }) {
    return RoutePlayerState(
      currentIndex: currentIndex ?? this.currentIndex,
      isPlaying: isPlaying ?? this.isPlaying,
      playbackSpeed: playbackSpeed ?? this.playbackSpeed,
    );
  }
}

class RoutePlayerNotifier extends AutoDisposeNotifier<RoutePlayerState> {
  Timer? _timer;
  int _maxIndex = 0;

  @override
  RoutePlayerState build() {
    ref.onDispose(() {
      _timer?.cancel();
    });
    return const RoutePlayerState(
      currentIndex: 0,
      isPlaying: false,
      playbackSpeed: 1.0,
    );
  }

  void initialize(int maxIndex) {
    _maxIndex = maxIndex;
    if (state.currentIndex > maxIndex) {
      state = state.copyWith(currentIndex: maxIndex);
    }
  }

  void togglePlay() {
    if (state.isPlaying) {
      pause();
    } else {
      play();
    }
  }

  void play() {
    if (_maxIndex <= 0) return;
    if (state.currentIndex >= _maxIndex) {
      state = state.copyWith(currentIndex: 0);
    }
    state = state.copyWith(isPlaying: true);
    _startTimer();
  }

  void pause() {
    _timer?.cancel();
    state = state.copyWith(isPlaying: false);
  }

  void seek(int index) {
    if (index < 0) index = 0;
    if (index > _maxIndex) index = _maxIndex;
    state = state.copyWith(currentIndex: index);
  }

  void setSpeed(double speed) {
    state = state.copyWith(playbackSpeed: speed);
    if (state.isPlaying) {
      _startTimer(); // Restart timer with new speed
    }
  }

  void _startTimer() {
    _timer?.cancel();
    // Default 1x speed is 1 step per 600ms, faster playback decreases interval
    final interval = (600 / state.playbackSpeed).round();
    _timer = Timer.periodic(Duration(milliseconds: interval), (timer) {
      if (state.currentIndex >= _maxIndex) {
        pause();
      } else {
        state = state.copyWith(currentIndex: state.currentIndex + 1);
      }
    });
  }
}

final routePlayerProvider = NotifierProvider.autoDispose<RoutePlayerNotifier, RoutePlayerState>(() {
  return RoutePlayerNotifier();
});
