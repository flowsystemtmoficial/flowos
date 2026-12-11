// ignore_for_file: deprecated_member_use, avoid_web_libraries_in_flutter
import 'dart:async';
import 'dart:convert';
import 'dart:html' as html;
import 'dart:math' as math;
import 'dart:ui_web' as ui;
import 'package:flutter/material.dart';

class YoutubeEmbedPlayer extends StatefulWidget {
  final String videoId;
  final double initialPositionSeconds;
  final ValueChanged<double>? onPositionChanged;
  final VoidCallback? onEnded;
  const YoutubeEmbedPlayer({
    super.key,
    required this.videoId,
    this.initialPositionSeconds = 0,
    this.onPositionChanged,
    this.onEnded,
  });

  @override
  State<YoutubeEmbedPlayer> createState() => _YoutubeEmbedPlayerState();
}

class _YoutubeEmbedPlayerState extends State<YoutubeEmbedPlayer> {
  late final String _view = 'yt-embed-${identityHashCode(this)}';
  late final html.IFrameElement _frame;
  StreamSubscription<html.MessageEvent>? _msgSub;
  StreamSubscription<html.Event>? _loadSub;

  double _currentTime = 0;
  double _duration = 0;
  bool _isPlaying = false;
  bool _endedFired = false;
  double _lastSavedPos = -10;
  double _speed = 1.0;
  String _quality = 'default';

  static const _speeds = [1.0, 1.25, 1.5, 2.0];
  static const _qualities = <({String id, String label})>[
    (id: 'default', label: 'Auto'),
    (id: 'hd1080', label: '1080p'),
    (id: 'hd720', label: '720p'),
    (id: 'large', label: '480p'),
    (id: 'medium', label: '360p'),
  ];

  String _embedUrl(String id, double startSec) {
    final start = startSec >= 2 ? '&start=${startSec.floor()}' : '';
    return 'https://www.youtube.com/embed/$id?controls=0&modestbranding=1&iv_load_policy=3&cc_load_policy=0&rel=0&disablekb=1&fs=0&playsinline=1$start&enablejsapi=1&origin=${Uri.encodeComponent(html.window.location.origin)}';
  }

  void _post(Map<String, dynamic> payload) {
    _frame.contentWindow?.postMessage(jsonEncode(payload), '*');
  }

  void _cmd(String func, [List<dynamic> args = const []]) {
    _post({'event': 'command', 'func': func, 'args': args});
  }

  void _desativarLegendas() {
    _cmd('unloadModule', ['captions']);
    _cmd('unloadModule', ['cc']);
    _cmd('setOption', ['captions', 'track', {}]);
  }

  void _initListening() {
    _post({'event': 'listening', 'id': _view});
    _cmd('addEventListener', ['onReady']);
    _cmd('addEventListener', ['onStateChange']);
    _desativarLegendas();
    if (_speed != 1.0) _cmd('setPlaybackRate', [_speed]);
    if (_quality != 'default') _cmd('setPlaybackQuality', [_quality]);
  }

  @override
  void initState() {
    super.initState();
    _currentTime = widget.initialPositionSeconds;
    _frame = html.IFrameElement()
      ..title = 'YouTube video player'
      ..src = _embedUrl(widget.videoId, widget.initialPositionSeconds)
      ..allow = 'accelerometer; autoplay; clipboard-write; encrypted-media; gyroscope; picture-in-picture; web-share'
      ..allowFullscreen = false
      ..style.border = '0'
      ..style.width = '100%'
      ..style.height = '100%'
      ..style.pointerEvents = 'none';
    ui.platformViewRegistry.registerViewFactory(_view, (_) => _frame);

    _loadSub = _frame.onLoad.listen((_) => _initListening());
    _msgSub = html.window.onMessage.listen((event) {
      if (!event.origin.contains('youtube')) return;
      dynamic raw = event.data;
      if (raw is String) {
        try {
          raw = jsonDecode(raw);
        } catch (_) {
          return;
        }
      }
      if (raw is! Map) return;
      final ev = raw['event'];
      if (ev == 'onReady') {
        _desativarLegendas();
      } else if (ev == 'infoDelivery' && raw['info'] is Map) {
        final info = raw['info'] as Map;
        final t = info['currentTime'];
        final d = info['duration'];
        final st = info['playerState'];
        if (st == 1 || st == 3) _desativarLegendas();
        if (!mounted) return;
        setState(() {
          if (t is num) {
            _currentTime = t.toDouble();
            if ((_currentTime - _lastSavedPos).abs() >= 5) {
              _lastSavedPos = _currentTime;
              widget.onPositionChanged?.call(_currentTime);
            }
          }
          if (d is num && d > 0) _duration = d.toDouble();
          if (st is num) {
            _isPlaying = st == 1;
            if (st == 2 && _currentTime > 0) widget.onPositionChanged?.call(_currentTime);
            if (st == 0 && !_endedFired) {
              _endedFired = true;
              widget.onPositionChanged?.call(0);
              widget.onEnded?.call();
            }
          }
        });
      } else if (ev == 'onStateChange' && raw['info'] is num) {
        if (!mounted) return;
        final st = raw['info'] as num;
        if (st == 1 || st == 3) _desativarLegendas();
        setState(() => _isPlaying = st == 1);
        if (st == 2 && _currentTime > 0) widget.onPositionChanged?.call(_currentTime);
        if (st == 0 && !_endedFired) {
          _endedFired = true;
          widget.onPositionChanged?.call(0);
          widget.onEnded?.call();
        }
      }
    });
  }

  @override
  void didUpdateWidget(covariant YoutubeEmbedPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.videoId != widget.videoId) {
      if (_currentTime > 0) widget.onPositionChanged?.call(_currentTime);
      _currentTime = widget.initialPositionSeconds;
      _duration = 0;
      _isPlaying = false;
      _endedFired = false;
      _lastSavedPos = -10;
      _frame.src = _embedUrl(widget.videoId, widget.initialPositionSeconds);
    }
  }

  @override
  void dispose() {
    if (_currentTime > 0) widget.onPositionChanged?.call(_currentTime);
    _msgSub?.cancel();
    _loadSub?.cancel();
    _frame.remove();
    super.dispose();
  }

  void _togglePlayPause() {
    if (_isPlaying) {
      _cmd('pauseVideo');
      setState(() => _isPlaying = false);
    } else {
      _cmd('playVideo');
      if (_speed != 1.0) _cmd('setPlaybackRate', [_speed]);
      setState(() => _isPlaying = true);
    }
  }

  void _seekTo(double targetSeconds) {
    final maxD = _duration > 0 ? _duration : double.infinity;
    final target = math.max(0.0, math.min(maxD, targetSeconds));
    _cmd('seekTo', [target, true]);
    setState(() => _currentTime = target);
  }

  void _setSpeed(double rate) {
    _cmd('setPlaybackRate', [rate]);
    setState(() => _speed = rate);
  }

  void _setQuality(String q) {
    _cmd('setPlaybackQuality', [q]);
    setState(() => _quality = q);
  }

  String _fmtTime(double seconds) {
    final total = seconds.floor();
    final h = total ~/ 3600;
    final m = (total % 3600) ~/ 60;
    final s = total % 60;
    final mm = m.toString().padLeft(2, '0');
    final ss = s.toString().padLeft(2, '0');
    return h > 0 ? '$h:$mm:$ss' : '$mm:$ss';
  }

  String _speedLabel(double r) => r == r.roundToDouble() ? '${r.toInt()}x' : '${r.toString().replaceAll('.', ',')}x';

  @override
  Widget build(BuildContext context) {
    final qualLabel = _qualities.where((q) => q.id == _quality).firstOrNull?.label ?? 'Auto';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AspectRatio(
          aspectRatio: 16 / 9,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Stack(
              fit: StackFit.expand,
              children: [
                HtmlElementView(viewType: _view),
                Positioned.fill(
                  child: MouseRegion(
                    cursor: SystemMouseCursors.click,
                    child: GestureDetector(
                      behavior: HitTestBehavior.translucent,
                      onTap: _togglePlayPause,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.fromLTRB(10, 4, 10, 8),
          decoration: BoxDecoration(
            color: const Color(0xFF0E1017),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
          ),
          child: Column(
            children: [
              if (_duration > 0)
                SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    trackHeight: 3,
                    thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                    overlayShape: const RoundSliderOverlayShape(overlayRadius: 12),
                    activeTrackColor: const Color(0xFF8B5CF6),
                    inactiveTrackColor: Colors.white12,
                    thumbColor: const Color(0xFF8B5CF6),
                  ),
                  child: Slider(
                    value: _currentTime.clamp(0.0, _duration),
                    max: _duration,
                    onChanged: _seekTo,
                  ),
                ),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 6,
                children: [
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      IconButton(
                        tooltip: 'Voltar 10s',
                        style: IconButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: BorderSide(color: Colors.white.withValues(alpha: 0.14)),
                        ),
                        onPressed: () => _seekTo(_currentTime - 10),
                        icon: const Icon(Icons.replay_10_rounded, size: 19),
                      ),
                      IconButton.filled(
                        tooltip: _isPlaying ? 'Pausar' : 'Reproduzir',
                        style: IconButton.styleFrom(
                          backgroundColor: const Color(0xFF8B5CF6),
                          foregroundColor: Colors.white,
                        ),
                        onPressed: _togglePlayPause,
                        icon: Icon(_isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded, size: 22),
                      ),
                      IconButton(
                        tooltip: 'Avançar 10s',
                        style: IconButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: BorderSide(color: Colors.white.withValues(alpha: 0.14)),
                        ),
                        onPressed: () => _seekTo(_currentTime + 10),
                        icon: const Icon(Icons.forward_10_rounded, size: 19),
                      ),
                    ],
                  ),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      PopupMenuButton<double>(
                        tooltip: 'Velocidade (${_speedLabel(_speed)})',
                        initialValue: _speed,
                        color: const Color(0xFF171923),
                        onSelected: _setSpeed,
                        itemBuilder: (_) => [
                          for (final s in _speeds)
                            PopupMenuItem<double>(
                              value: s,
                              child: Text(_speedLabel(s), style: const TextStyle(color: Colors.white)),
                            ),
                        ],
                        child: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: _speed != 1.0 ? const Color(0xFF8B5CF6).withValues(alpha: 0.22) : Colors.white.withValues(alpha: 0.06),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: _speed != 1.0 ? const Color(0xFF8B5CF6) : Colors.white.withValues(alpha: 0.14),
                            ),
                          ),
                          child: const Icon(Icons.speed_rounded, size: 17, color: Colors.white),
                        ),
                      ),
                      PopupMenuButton<String>(
                        tooltip: 'Qualidade ($qualLabel)',
                        initialValue: _quality,
                        color: const Color(0xFF171923),
                        onSelected: _setQuality,
                        itemBuilder: (_) => [
                          for (final q in _qualities)
                            PopupMenuItem<String>(
                              value: q.id,
                              child: Text(q.label, style: const TextStyle(color: Colors.white)),
                            ),
                        ],
                        child: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.06),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
                          ),
                          child: const Icon(Icons.hd_rounded, size: 17, color: Colors.white70),
                        ),
                      ),
                      Text(
                        _duration > 0 ? '${_fmtTime(_currentTime)} / ${_fmtTime(_duration)}' : _fmtTime(_currentTime),
                        style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
