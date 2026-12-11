import 'package:flutter/material.dart';

import '../../app/theme.dart';

class MediaPosterCard extends StatelessWidget {
  const MediaPosterCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.accentColors,
    required this.onTap,
    this.badge,
    this.progress,
    this.isFavorite = false,
    this.onToggleFavorite,
    this.width = 148,
    this.height = 216,
    this.icon = Icons.movie_creation_rounded,
  });

  final String title;
  final String subtitle;
  final List<Color> accentColors;
  final VoidCallback onTap;
  final String? badge;
  final double? progress;
  final bool isFavorite;
  final VoidCallback? onToggleFavorite;
  final double width;
  final double height;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final gradientColors = accentColors.length >= 2
        ? accentColors
        : [ConectaColors.primaryBlue, ConectaColors.primaryPurple];

    return SizedBox(
      width: width,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: width,
                height: height,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: ConectaColors.surfaceBorder),
                  gradient: LinearGradient(
                    colors: [
                      gradientColors[0].withValues(alpha: 0.85),
                      gradientColors[1].withValues(alpha: 0.9),
                      ConectaColors.surface,
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: Stack(
                  children: [
                    Center(
                      child: Icon(
                        icon,
                        size: 46,
                        color: Colors.white.withValues(alpha: 0.25),
                      ),
                    ),
                    Positioned(
                      left: 10,
                      right: 10,
                      bottom: 12,
                      child: Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                          height: 1.2,
                        ),
                      ),
                    ),
                    if (badge != null)
                      Positioned(
                        top: 8,
                        left: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: ConectaColors.background.withValues(
                              alpha: 0.78,
                            ),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            badge!,
                            style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              color: ConectaColors.accentCyan,
                            ),
                          ),
                        ),
                      ),
                    if (onToggleFavorite != null)
                      Positioned(
                        top: 4,
                        right: 4,
                        child: IconButton(
                          onPressed: onToggleFavorite,
                          iconSize: 20,
                          style: IconButton.styleFrom(
                            backgroundColor: ConectaColors.background
                                .withValues(alpha: 0.65),
                            padding: const EdgeInsets.all(6),
                            minimumSize: const Size(32, 32),
                          ),
                          icon: Icon(
                            isFavorite
                                ? Icons.favorite_rounded
                                : Icons.favorite_border_rounded,
                            color: isFavorite
                                ? ConectaColors.accentPurple
                                : Colors.white,
                          ),
                        ),
                      ),
                    if (progress != null && progress! > 0)
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        child: ClipRRect(
                          borderRadius: const BorderRadius.vertical(
                            bottom: Radius.circular(16),
                          ),
                          child: LinearProgressIndicator(
                            value: progress!.clamp(0.0, 1.0),
                            minHeight: 4,
                            backgroundColor: Colors.black45,
                            valueColor: const AlwaysStoppedAnimation<Color>(
                              ConectaColors.accentCyan,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: ConectaColors.textPrimary,
                  fontWeight: FontWeight.w600,
                  fontSize: 13.5,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: ConectaColors.textSecondary,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
