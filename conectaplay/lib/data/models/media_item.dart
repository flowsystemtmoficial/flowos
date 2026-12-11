import 'package:flutter/material.dart';

enum MediaKind {
  movie,
  series,
  channel,
}

class MediaItem {
  const MediaItem({
    required this.id,
    required this.title,
    required this.description,
    required this.year,
    required this.category,
    required this.kind,
    required this.durationLabel,
    required this.videoUrl,
    required this.accentColors,
    this.posterUrl,
    this.rating = '14',
    this.isFeatured = false,
    this.isRecent = false,
    this.watchProgress = 0.0,
  });

  final String id;
  final String title;
  final String description;
  final int year;
  final String category;
  final MediaKind kind;
  final String durationLabel;
  final String videoUrl;
  final List<Color> accentColors;
  final String? posterUrl;
  final String rating;
  final bool isFeatured;
  final bool isRecent;
  final double watchProgress;

  MediaItem copyWith({double? watchProgress}) {
    return MediaItem(
      id: id,
      title: title,
      description: description,
      year: year,
      category: category,
      kind: kind,
      durationLabel: durationLabel,
      videoUrl: videoUrl,
      accentColors: accentColors,
      posterUrl: posterUrl,
      rating: rating,
      isFeatured: isFeatured,
      isRecent: isRecent,
      watchProgress: watchProgress ?? this.watchProgress,
    );
  }
}
