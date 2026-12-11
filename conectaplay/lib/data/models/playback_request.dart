class PlaybackRequest {
  const PlaybackRequest({
    required this.contentId,
    required this.title,
    required this.subtitle,
    required this.videoUrl,
    this.isLive = false,
  });

  final String contentId;
  final String title;
  final String subtitle;
  final String videoUrl;
  final bool isLive;
}
