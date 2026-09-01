import 'dart:ui';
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

  @override
  void initState() {
    super.initState();
    _initializeVideo();
  }

  Future<void> _initializeVideo() async {
    try {
      final network = widget.networkUrl?.trim() ?? '';
      if (network.isNotEmpty) {
        _controller = VideoPlayerController.networkUrl(Uri.parse(network));
      } else {
        _controller = VideoPlayerController.asset(widget.videoPath);
      }
      await _controller!.initialize();
      if (!mounted) return;

      _controller!.addListener(_videoListener);
      await _controller!.setVolume(1.0);
      await _controller!.play();

      if (mounted) {
        setState(() {
          _isInitialized = true;
        });
      }
    } catch (e) {
      debugPrint('Erro ao inicializar vídeo de abertura: $e');
      // Em caso de erro, avança direto para o app
      _complete();
    }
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
    // Notifica o pai — o app.dart toma conta do que mostrar a seguir
    widget.onFinished();
  }

  @override
  void dispose() {
    _controller?.removeListener(_videoListener);
    _controller?.dispose();
    super.dispose();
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
                  width: _controller!.value.size.width,
                  height: _controller!.value.size.height,
                  child: VideoPlayer(_controller!),
                ),
              ),
            ),

          // Botão Pular com Glassmorphism — aparece só quando o vídeo está pronto
          if (_isInitialized)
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
