import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme.dart';
import '../../../core/widgets/state_views.dart';
import '../../../data/models/playback_request.dart';
import '../../../data/models/series_models.dart';
import '../../favorites/providers/favorites_provider.dart';
import '../../home/providers/catalog_providers.dart';

class SeriesDetailScreen extends ConsumerStatefulWidget {
  const SeriesDetailScreen({
    super.key,
    required this.seriesId,
    this.initialSeries,
  });

  final String seriesId;
  final SeriesItem? initialSeries;

  @override
  ConsumerState<SeriesDetailScreen> createState() => _SeriesDetailScreenState();
}

class _SeriesDetailScreenState extends ConsumerState<SeriesDetailScreen> {
  int _selectedSeasonIndex = 0;

  @override
  Widget build(BuildContext context) {
    final seriesAsync = ref.watch(seriesProvider);
    final favorites = ref.watch(favoritesProvider);

    final series = widget.initialSeries ??
        seriesAsync.valueOrNull
            ?.where((s) => s.id == widget.seriesId)
            .firstOrNull;

    if (series == null) {
      if (seriesAsync.isLoading) {
        return const Scaffold(body: LoadingStateView());
      }
      return Scaffold(
        appBar: AppBar(),
        body: EmptyStateView(
          icon: Icons.tv_off_rounded,
          title: 'Série não encontrada',
          subtitle: 'Não foi possível carregar os episódios desta série.',
          actionLabel: 'Voltar',
          onAction: () => context.pop(),
        ),
      );
    }

    final isFavorite = favorites.contains(series.id);
    final safeSeasonIndex =
        _selectedSeasonIndex.clamp(0, series.seasons.length - 1);
    final currentSeason = series.seasons[safeSeasonIndex];

    return Scaffold(
      appBar: AppBar(
        title: Text(series.title),
        actions: [
          IconButton(
            onPressed: () =>
                ref.read(favoritesProvider.notifier).toggle(series.id),
            icon: Icon(
              isFavorite
                  ? Icons.favorite_rounded
                  : Icons.favorite_border_rounded,
              color: isFavorite ? ConectaColors.accentPurple : null,
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: ConectaColors.surfaceBorder),
              gradient: LinearGradient(
                colors: [
                  series.accentColors.first,
                  series.accentColors.last,
                  ConectaColors.surface,
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Chip(label: Text('${series.category} • ${series.year}')),
                const SizedBox(height: 12),
                Text(
                  series.title,
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  series.description,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.9),
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          const Text(
            'Temporadas',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: ConectaColors.textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: List.generate(series.seasons.length, (index) {
              final season = series.seasons[index];
              return ChoiceChip(
                label: Text(season.title),
                selected: index == safeSeasonIndex,
                onSelected: (_) => setState(() => _selectedSeasonIndex = index),
              );
            }),
          ),
          const SizedBox(height: 18),
          Text(
            'Episódios (${currentSeason.episodes.length})',
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: ConectaColors.textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          ...currentSeason.episodes.map((ep) {
            return Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                leading: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    gradient: ConectaColors.brandGradient,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Center(
                    child: Text(
                      '${ep.number}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
                title: Text(
                  ep.title,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  '${ep.durationLabel} • ${ep.description}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: ConectaColors.textSecondary,
                    fontSize: 12.5,
                  ),
                ),
                trailing: const Icon(
                  Icons.play_circle_fill_rounded,
                  color: ConectaColors.accentCyan,
                  size: 32,
                ),
                onTap: () => context.push(
                  '/player',
                  extra: PlaybackRequest(
                    contentId: ep.id,
                    title: '${series.title} • Ep. ${ep.number}',
                    subtitle: '${currentSeason.title} • ${ep.title}',
                    videoUrl: ep.videoUrl,
                  ),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}
