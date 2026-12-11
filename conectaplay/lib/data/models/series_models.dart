import 'package:flutter/material.dart';

class EpisodeItem {
  const EpisodeItem({
    required this.id,
    required this.number,
    required this.title,
    required this.description,
    required this.durationLabel,
    required this.videoUrl,
  });

  final String id;
  final int number;
  final String title;
  final String description;
  final String durationLabel;
  final String videoUrl;
}

class SeasonItem {
  const SeasonItem({
    required this.number,
    required this.title,
    required this.episodes,
  });

  final int number;
  final String title;
  final List<EpisodeItem> episodes;
}

class SeriesItem {
  const SeriesItem({
    required this.id,
    required this.title,
    required this.description,
    required this.year,
    required this.category,
    required this.accentColors,
    required this.seasons,
    this.posterUrl,
    this.rating = '14',
    this.isFeatured = false,
    this.isRecent = false,
  });

  final String id;
  final String title;
  final String description;
  final int year;
  final String category;
  final List<Color> accentColors;
  final List<SeasonItem> seasons;
  final String? posterUrl;
  final String rating;
  final bool isFeatured;
  final bool isRecent;

  int get totalEpisodes =>
      seasons.fold(0, (total, season) => total + season.episodes.length);
}
