import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

class SpotifyEmbedPlayer extends StatelessWidget {
  final String embedUrl;
  final double height;
  const SpotifyEmbedPlayer({super.key, required this.embedUrl, this.height = 152});

  @override
  Widget build(BuildContext context) {
    final openUrl = embedUrl.replaceFirst('/embed/', '/').split('?').first;
    return Container(
      height: height.clamp(80, 140).toDouble(),
      decoration: BoxDecoration(
        color: const Color(0xFF161925),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white12),
      ),
      child: Center(
        child: FilledButton.icon(
          style: FilledButton.styleFrom(backgroundColor: const Color(0xFF1DB954), foregroundColor: Colors.black),
          onPressed: () => launchUrl(Uri.parse(openUrl), mode: LaunchMode.externalApplication),
          icon: const Icon(Icons.play_arrow_rounded),
          label: const Text('Abrir no Spotify'),
        ),
      ),
    );
  }
}
