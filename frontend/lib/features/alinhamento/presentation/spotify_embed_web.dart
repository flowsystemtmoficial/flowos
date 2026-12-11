// ignore_for_file: deprecated_member_use, avoid_web_libraries_in_flutter
import 'dart:html' as html;
import 'dart:ui_web' as ui;
import 'package:flutter/material.dart';

class SpotifyEmbedPlayer extends StatefulWidget {
  final String embedUrl;
  final double height;
  const SpotifyEmbedPlayer({super.key, required this.embedUrl, this.height = 352});

  @override
  State<SpotifyEmbedPlayer> createState() => _SpotifyEmbedPlayerState();
}

class _SpotifyEmbedPlayerState extends State<SpotifyEmbedPlayer> {
  late final String _view = 'sp-embed-${identityHashCode(this)}';
  late final html.IFrameElement _frame;

  @override
  void initState() {
    super.initState();
    _frame = html.IFrameElement()
      ..title = 'Spotify player'
      ..src = widget.embedUrl
      ..allow = 'autoplay; clipboard-write; encrypted-media; fullscreen; picture-in-picture'
      ..style.border = '0'
      ..style.borderRadius = '12px'
      ..style.width = '100%'
      ..style.height = '100%';
    ui.platformViewRegistry.registerViewFactory(_view, (_) => _frame);
  }

  @override
  void didUpdateWidget(covariant SpotifyEmbedPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.embedUrl != widget.embedUrl) {
      _frame.src = widget.embedUrl;
    }
  }

  @override
  void dispose() {
    _frame.remove();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    height: widget.height,
    child: ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: HtmlElementView(viewType: _view),
    ),
  );
}
