import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:video_player/video_player.dart';

import '../../../app/theme.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/widgets/state_views.dart';
import '../../../data/models/playback_request.dart';
import '../../../data/repositories/media_source_repository.dart';
import '../providers/watch_progress_provider.dart';

final mediaSourceRepositoryProvider = Provider<MediaSourceRepository>(
  (ref) => createMediaSourceRepository(),
);

class PlayerScreen extends ConsumerStatefulWidget {
  const PlayerScreen({
    super.key,
    required this.request,
  });

  final PlaybackRequest request;

  @override
  ConsumerState<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends ConsumerState<PlayerScreen> {
  VideoPlayerController? _controller;
  bool _isInitializing = true;
  bool _isFullscreen = false;
  bool _showControls = true;
  String? _errorMessage;
  double _volume = 1.0;
  Timer? _hideControlsTimer;
  Timer? _progressSaveTimer;

  @override
  void initState() {
    super.initState();
    _initPlayer();
  }

  Future<void> _initPlayer() async {
    setState(() {
      _isInitializing = true;
      _errorMessage = null;
    });

    try {
      final resolved = await ref
          .read(mediaSourceRepositoryProvider)
          .preparePlayback(widget.request);

      final uri = Uri.tryParse(resolved.videoUrl);
      if (uri == null || !uri.hasScheme) {
        throw const FormatException('URL de mídia inválida.');
      }

      final controller = VideoPlayerController.networkUrl(uri);
      await controller.initialize();
      await controller.setVolume(_volume);

      if (!widget.request.isLive && controller.value.duration.inMilliseconds > 0) {
        final savedProgress = ref
            .read(watchProgressProvider.notifier)
            .progressFor(widget.request.contentId);
        if (savedProgress > 0.02 && savedProgress < 0.95) {
          final targetMs =
              (controller.value.duration.inMilliseconds * savedProgress).round();
          await controller.seekTo(Duration(milliseconds: targetMs));
        }
      }

      await controller.play();

      controller.addListener(_onPlayerUpdate);
      _controller = controller;
      _startProgressTimer();

      if (mounted) {
        setState(() => _isInitializing = false);
        _scheduleHideControls();
      }
    } on AppException catch (error) {
      if (mounted) {
        setState(() {
          _isInitializing = false;
          _errorMessage = error.message;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isInitializing = false;
          _errorMessage =
              'Não foi possível carregar este vídeo. Verifique sua conexão e tente novamente.';
        });
      }
    }
  }

  void _startProgressTimer() {
    _progressSaveTimer?.cancel();
    if (widget.request.isLive) return;
    _progressSaveTimer = Timer.periodic(
      const Duration(seconds: 5),
      (_) => _persistCurrentProgress(),
    );
  }

  void _persistCurrentProgress() {
    if (widget.request.isLive) return;
    final value = _controller?.value;
    if (value == null || !value.isInitialized) return;
    final totalMs = value.duration.inMilliseconds;
    if (totalMs <= 0) return;
    final ratio = value.position.inMilliseconds / totalMs;
    ref
        .read(watchProgressProvider.notifier)
        .saveProgress(widget.request.contentId, ratio);
  }

  void _onPlayerUpdate() {
    if (!mounted) return;
    final value = _controller?.value;
    if (value != null && value.hasError && _errorMessage == null) {
      setState(() {
        _errorMessage = 'Falha na reprodução do vídeo. Tente novamente.';
      });
    } else {
      setState(() {});
    }
  }

  void _scheduleHideControls() {
    _hideControlsTimer?.cancel();
    _hideControlsTimer = Timer(const Duration(seconds: 4), () {
      if (mounted && (_controller?.value.isPlaying ?? false)) {
        setState(() => _showControls = false);
      }
    });
  }

  void _toggleControls() {
    setState(() => _showControls = !_showControls);
    if (_showControls) {
      _scheduleHideControls();
    }
  }

  Future<void> _togglePlayPause() async {
    final controller = _controller;
    if (controller == null) return;
    if (controller.value.isPlaying) {
      await controller.pause();
      _persistCurrentProgress();
      _hideControlsTimer?.cancel();
      if (mounted) setState(() => _showControls = true);
    } else {
      await controller.play();
      _scheduleHideControls();
    }
  }

  Future<void> _toggleFullscreen() async {
    final next = !_isFullscreen;
    setState(() => _isFullscreen = next);
    if (next) {
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
      await SystemChrome.setPreferredOrientations(const [
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
    } else {
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
      await SystemChrome.setPreferredOrientations(const [
        DeviceOrientation.portraitUp,
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
    }
  }

  Future<void> _setVolume(double value) async {
    setState(() => _volume = value);
    await _controller?.setVolume(value);
  }

  String _formatDuration(Duration duration) {
    final hours = duration.inHours;
    final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    if (hours > 0) {
      return '$hours:$minutes:$seconds';
    }
    return '$minutes:$seconds';
  }

  @override
  void dispose() {
    _persistCurrentProgress();
    _progressSaveTimer?.cancel();
    _hideControlsTimer?.cancel();
    _controller?.removeListener(_onPlayerUpdate);
    _controller?.dispose();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setPreferredOrientations(const [
      DeviceOrientation.portraitUp,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    final value = controller?.value;

    return PopScope(
      canPop: !_isFullscreen,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _isFullscreen) {
          _toggleFullscreen();
        }
      },
      child: Scaffold(
      backgroundColor: Colors.black,
      appBar: _isFullscreen
          ? null
          : AppBar(
              backgroundColor: Colors.black,
              title: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.request.title,
                    style: const TextStyle(fontSize: 16),
                  ),
                  Text(
                    widget.request.subtitle,
                    style: const TextStyle(
                      fontSize: 12,
                      color: ConectaColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
      body: SafeArea(
        child: _errorMessage != null
            ? ErrorStateView(
                message: _errorMessage!,
                onRetry: () {
                  _controller?.dispose();
                  _controller = null;
                  _initPlayer();
                },
              )
            : _isInitializing || controller == null || !(value?.isInitialized ?? false)
                ? const LoadingStateView(message: 'Preparando reprodução...')
                : GestureDetector(
                    onTap: _toggleControls,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Center(
                          child: AspectRatio(
                            aspectRatio: value!.aspectRatio == 0
                                ? 16 / 9
                                : value.aspectRatio,
                            child: VideoPlayer(controller),
                          ),
                        ),
                        if (value.isBuffering)
                          const CircularProgressIndicator(
                            color: ConectaColors.accentCyan,
                          ),
                        if (_showControls)
                          Positioned.fill(
                            child: Container(
                              color: Colors.black.withValues(alpha: 0.38),
                              child: Column(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 8,
                                    ),
                                    child: Row(
                                      children: [
                                        if (_isFullscreen)
                                          IconButton(
                                            onPressed: _toggleFullscreen,
                                            icon: const Icon(
                                              Icons.arrow_back_rounded,
                                              color: Colors.white,
                                            ),
                                          ),
                                        Expanded(
                                          child: Text(
                                            widget.request.title,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                        if (widget.request.isLive)
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 10,
                                              vertical: 4,
                                            ),
                                            decoration: BoxDecoration(
                                              color: ConectaColors.error,
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                            ),
                                            child: const Text(
                                              'AO VIVO (DEMO)',
                                              style: TextStyle(
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.w800,
                                                color: Colors.white,
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                  IconButton(
                                    onPressed: _togglePlayPause,
                                    iconSize: 64,
                                    color: Colors.white,
                                    icon: Icon(
                                      value.isPlaying
                                          ? Icons.pause_circle_filled_rounded
                                          : Icons.play_circle_filled_rounded,
                                    ),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      14,
                                      0,
                                      14,
                                      12,
                                    ),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        if (!widget.request.isLive &&
                                            value.duration.inMilliseconds > 0)
                                          Row(
                                            children: [
                                              Text(
                                                _formatDuration(value.position),
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  color: Colors.white,
                                                ),
                                              ),
                                              Expanded(
                                                child: Slider(
                                                  value: value
                                                      .position.inMilliseconds
                                                      .clamp(
                                                        0,
                                                        value.duration
                                                            .inMilliseconds,
                                                      )
                                                      .toDouble(),
                                                  max: value
                                                      .duration.inMilliseconds
                                                      .toDouble(),
                                                  activeColor:
                                                      ConectaColors.accentCyan,
                                                  inactiveColor:
                                                      Colors.white24,
                                                  onChanged: (ms) {
                                                    controller.seekTo(
                                                      Duration(
                                                        milliseconds:
                                                            ms.round(),
                                                      ),
                                                    );
                                                    _scheduleHideControls();
                                                  },
                                                ),
                                              ),
                                              Text(
                                                _formatDuration(value.duration),
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  color: Colors.white,
                                                ),
                                              ),
                                            ],
                                          ),
                                        Row(
                                          children: [
                                            IconButton(
                                              onPressed: _togglePlayPause,
                                              color: Colors.white,
                                              icon: Icon(
                                                value.isPlaying
                                                    ? Icons.pause_rounded
                                                    : Icons.play_arrow_rounded,
                                              ),
                                            ),
                                            IconButton(
                                              onPressed: () => _setVolume(
                                                _volume > 0 ? 0.0 : 1.0,
                                              ),
                                              color: Colors.white,
                                              icon: Icon(
                                                _volume == 0
                                                    ? Icons.volume_off_rounded
                                                    : Icons.volume_up_rounded,
                                              ),
                                            ),
                                            SizedBox(
                                              width: 110,
                                              child: Slider(
                                                value: _volume,
                                                min: 0.0,
                                                max: 1.0,
                                                activeColor:
                                                    ConectaColors.primaryBlue,
                                                inactiveColor: Colors.white24,
                                                onChanged: _setVolume,
                                              ),
                                            ),
                                            const Spacer(),
                                            IconButton(
                                              onPressed: _toggleFullscreen,
                                              color: Colors.white,
                                              tooltip: _isFullscreen
                                                  ? 'Sair da tela cheia'
                                                  : 'Tela cheia horizontal',
                                              icon: Icon(
                                                _isFullscreen
                                                    ? Icons
                                                        .fullscreen_exit_rounded
                                                    : Icons.fullscreen_rounded,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
      ),
    ),
    );
  }
}
