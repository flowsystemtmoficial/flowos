import 'dart:async';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

/// Widget de Splash Screen baseado em vídeo.
/// Exibe o vídeo em tela cheia e dispara [onFinished] ao terminar ou ao pular.
class SplashVideoScreen extends StatefulWidget {
  final String videoPath;
  final String? networkUrl;
  final VoidCallback onFinished;

  const SplashVideoScreen({
    super.key,
    required this.videoPath,
    this.networkUrl,
    required this.onFinished,
  });

  @override
  State<SplashVideoScreen> createState() => _SplashVideoScreenState();
}

class _SplashVideoScreenState extends State<SplashVideoScreen> {
  VideoPlayerController? _controller;
  bool _isInitialized = false;
  bool _finishedCalled = false;
  bool _showSkipButton = false;
  Timer? _skipButtonTimer;
  Timer? _playbackWatchdog;
  Timer? _maxDurationTimer;

  @override
  void initState() {
    super.initState();
    if (kIsWeb) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _complete());
      return;
    }
    _skipButtonTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _showSkipButton = true);
    });
    _initializeVideo();
  }

  Future<void> _initializeVideo() async {
    try {
      final network = widget.networkUrl?.trim() ?? '';
      if (network.isNotEmpty) {
        _controller = VideoPlayerController.networkUrl(
          Uri.parse(network),
          videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true),
        );
      } else {
        _controller = VideoPlayerController.asset(widget.videoPath);
      }
      await _controller!.initialize();
      if (!mounted) return;

      _controller!.addListener(_videoListener);
      // iOS/Safari bloqueia autoplay com som — mute garante reprodução.
      await _controller!.setVolume(0);
      await _controller!.play();
      _startPlaybackWatchdog();

      if (mounted) {
        setState(() {
          _isInitialized = true;
          _showSkipButton = true;
        });
      }
    } catch (e) {
      debugPrint('Erro ao inicializar vídeo de abertura: $e');
      _complete();
    }
  }

  void _startPlaybackWatchdog() {
    _playbackWatchdog?.cancel();
    _maxDurationTimer?.cancel();

    _playbackWatchdog = Timer(const Duration(seconds: 2), () {
      if (_finishedCalled || !mounted || _controller == null) return;
      final value = _controller!.value;
      final hasNoFrame =
          value.size.width <= 0 || value.size.height <= 0;
      if (hasNoFrame || (!value.isPlaying && value.position == Duration.zero)) {
        debugPrint('Splash: vídeo não reproduziu — avançando automaticamente');
        _complete();
      }
    });

    _maxDurationTimer = Timer(const Duration(seconds: 15), () {
      if (!_finishedCalled) _complete();
    });
  }

  void _videoListener() {
    if (_finishedCalled) return;

    final value = _controller!.value;
    final duration = value.duration;
    final position = value.position;

    // Detecta fim do vídeo: parou de tocar e está no final (tolerância de 300ms)
    if (duration > Duration.zero &&
        !value.isPlaying &&
        position > Duration.zero &&
        (position >= duration || duration - position < const Duration(milliseconds: 300))) {
      _complete();
    }
  }

  void _complete() {
    if (_finishedCalled) return;
    _finishedCalled = true;
    _playbackWatchdog?.cancel();
    _maxDurationTimer?.cancel();
    _skipButtonTimer?.cancel();
    widget.onFinished();
  }

  @override
  void dispose() {
    _playbackWatchdog?.cancel();
    _maxDurationTimer?.cancel();
    _skipButtonTimer?.cancel();
    _controller?.removeListener(_videoListener);
    _controller?.dispose();
    super.dispose();
  }

  double get _videoWidth {
    final width = _controller?.value.size.width ?? 0;
    return width > 0 ? width : 720;
  }

  double get _videoHeight {
    final height = _controller?.value.size.height ?? 0;
    return height > 0 ? height : 1280;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0B0C10),
      body: Stack(
        children: [
          // Vídeo em tela cheia — fundo preto enquanto carrega (sem spinner)
          if (_isInitialized)
            Positioned.fill(
              child: FittedBox(
                fit: BoxFit.cover,
                child: SizedBox(
                  width: _videoWidth,
                  height: _videoHeight,
                  child: VideoPlayer(_controller!),
                ),
              ),
            ),

          // Botão Pular — visível após 2s mesmo se o vídeo não carregar
          if (_showSkipButton)
            Positioned(
              bottom: 24,
              right: 24,
              child: SafeArea(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(30),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(30),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.2),
                          width: 1.5,
                        ),
                      ),
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: _complete,
                          borderRadius: BorderRadius.circular(30),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 24,
                              vertical: 12,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'Pular',
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.9),
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Icon(
                                  Icons.arrow_forward_ios,
                                  size: 14,
                                  color: Colors.white.withValues(alpha: 0.9),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
