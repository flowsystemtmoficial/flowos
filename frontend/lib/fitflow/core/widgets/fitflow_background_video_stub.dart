import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';

/// Vídeo de fundo (login/splash) em plataformas nativas.
class FitflowBackgroundVideo extends StatefulWidget {
  const FitflowBackgroundVideo({
    super.key,
    this.networkUrl,
    this.assetPath = 'assets/images/video_login.mp4',
  });

  final String? networkUrl;
  final String assetPath;

  @override
  State<FitflowBackgroundVideo> createState() => _FitflowBackgroundVideoState();
}

class _FitflowBackgroundVideoState extends State<FitflowBackgroundVideo> {
  VideoPlayerController? _controller;
  String? _activeSource;

  @override
  void initState() {
    super.initState();
    _loadVideo();
  }

  @override
  void didUpdateWidget(covariant FitflowBackgroundVideo oldWidget) {
    super.didUpdateWidget(oldWidget);
    final nextSource = _resolveSource();
    if (nextSource != _activeSource) {
      _loadVideo();
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  String _resolveSource() {
    final network = widget.networkUrl?.trim() ?? '';
    return network.isNotEmpty ? network : widget.assetPath;
  }

  Future<void> _loadVideo() async {
    final source = _resolveSource();
    if (source == _activeSource &&
        _controller != null &&
        _controller!.value.isInitialized) {
      return;
    }

    _activeSource = source;
    await _controller?.dispose();

    final network = widget.networkUrl?.trim() ?? '';
    final controller = network.isNotEmpty
        ? VideoPlayerController.networkUrl(
            Uri.parse(network),
            videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true),
          )
        : VideoPlayerController.asset(widget.assetPath);

    _controller = controller;

    try {
      await controller.initialize();
      if (!mounted || _activeSource != source) {
        await controller.dispose();
        return;
      }
      await controller.setVolume(0);
      await controller.setLooping(true);
      await controller.play();
      if (mounted) setState(() {});
    } catch (e) {
      debugPrint('FitflowBackgroundVideo: erro ao carregar $source: $e');
      if (!mounted) return;
      if (network.isNotEmpty) {
        await controller.dispose();
        _activeSource = null;
        await _loadAssetFallback();
      }
    }
  }

  Future<bool> _assetExists(String path) async {
    try {
      await rootBundle.load(path);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> _loadAssetFallback() async {
    if (!await _assetExists(widget.assetPath)) {
      debugPrint(
        'FitflowBackgroundVideo: asset ${widget.assetPath} ausente — mantém fundo estático.',
      );
      if (mounted) setState(() => _controller = null);
      return;
    }
    final controller = VideoPlayerController.asset(widget.assetPath);
    _controller = controller;
    _activeSource = widget.assetPath;
    try {
      await controller.initialize();
      if (!mounted) return;
      await controller.setVolume(0);
      await controller.setLooping(true);
      await controller.play();
      if (mounted) setState(() {});
    } catch (e) {
      debugPrint('FitflowBackgroundVideo: fallback asset falhou: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    final videoReady =
        controller != null && controller.value.isInitialized;

    return Stack(
      fit: StackFit.expand,
      children: [
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFF0B0C10),
                Color(0xFF151820),
                Color(0xFF0B0C10),
              ],
            ),
          ),
        ),
        if (videoReady)
          FittedBox(
            fit: BoxFit.cover,
            child: SizedBox(
              width: controller.value.size.width > 0
                  ? controller.value.size.width
                  : 720,
              height: controller.value.size.height > 0
                  ? controller.value.size.height
                  : 1280,
              child: VideoPlayer(controller),
            ),
          ),
      ],
    );
  }
}
