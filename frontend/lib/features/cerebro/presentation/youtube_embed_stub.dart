import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

class YoutubeEmbedPlayer extends StatelessWidget {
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
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 16 / 9,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.black54,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.white12),
        ),
        child: Center(
          child: FilledButton.icon(
            onPressed: () => launchUrl(Uri.parse('https://www.youtube.com/watch?v=$videoId'), mode: LaunchMode.externalApplication),
            icon: const Icon(Icons.play_arrow_rounded),
            label: const Text('Assistir no YouTube'),
          ),
        ),
      ),
    );
  }
}
