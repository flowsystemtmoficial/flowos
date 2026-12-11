import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme.dart';
import '../../../core/widgets/state_views.dart';
import '../../../data/models/media_item.dart';
import '../../../data/models/playback_request.dart';
import '../../favorites/providers/favorites_provider.dart';
import '../../home/providers/catalog_providers.dart';

class MovieDetailScreen extends ConsumerWidget {
  const MovieDetailScreen({
    super.key,
    required this.movieId,
    this.initialMovie,
  });

  final String movieId;
  final MediaItem? initialMovie;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final moviesAsync = ref.watch(moviesProvider);
    final favorites = ref.watch(favoritesProvider);

    final movie = initialMovie ??
        moviesAsync.valueOrNull?.where((m) => m.id == movieId).firstOrNull;

    if (movie == null) {
      if (moviesAsync.isLoading) {
        return const Scaffold(body: LoadingStateView());
      }
      return Scaffold(
        appBar: AppBar(),
        body: EmptyStateView(
          icon: Icons.movie_outlined,
          title: 'Filme não encontrado',
          subtitle: 'Não foi possível localizar os detalhes deste título.',
          actionLabel: 'Voltar',
          onAction: () => context.pop(),
        ),
      );
    }

    final isFavorite = favorites.contains(movie.id);

    return Scaffold(
      appBar: AppBar(
        title: Text(movie.title),
        actions: [
          IconButton(
            onPressed: () =>
                ref.read(favoritesProvider.notifier).toggle(movie.id),
            tooltip:
                isFavorite ? 'Remover dos favoritos' : 'Adicionar aos favoritos',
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
            height: 240,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: ConectaColors.surfaceBorder),
              gradient: LinearGradient(
                colors: [
                  movie.accentColors.first,
                  movie.accentColors.last,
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
                    Icons.movie_creation_rounded,
                    size: 72,
                    color: Colors.white.withValues(alpha: 0.25),
                  ),
                ),
                Positioned(
                  left: 16,
                  bottom: 16,
                  right: 16,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Chip(label: Text(movie.category)),
                      const SizedBox(height: 8),
                      Text(
                        movie.title,
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            children: [
              _MetaBadge(icon: Icons.calendar_today_rounded, label: '${movie.year}'),
              _MetaBadge(icon: Icons.schedule_rounded, label: movie.durationLabel),
              _MetaBadge(icon: Icons.verified_user_outlined, label: 'Classificação ${movie.rating}'),
            ],
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () => context.push(
                '/player',
                extra: PlaybackRequest(
                  contentId: movie.id,
                  title: movie.title,
                  subtitle: '${movie.category} • ${movie.year}',
                  videoUrl: movie.videoUrl,
                ),
              ),
              icon: const Icon(Icons.play_arrow_rounded),
              label: const Text('Assistir agora'),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () =>
                  ref.read(favoritesProvider.notifier).toggle(movie.id),
              icon: Icon(
                isFavorite
                    ? Icons.favorite_rounded
                    : Icons.favorite_border_rounded,
                color: isFavorite ? ConectaColors.accentPurple : null,
              ),
              label: Text(
                isFavorite
                    ? 'Remover dos Favoritos'
                    : 'Adicionar aos Favoritos',
              ),
            ),
          ),
          const SizedBox(height: 22),
          const Text(
            'Sinopse',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: ConectaColors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            movie.description,
            style: const TextStyle(
              fontSize: 14.5,
              height: 1.5,
              color: ConectaColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _MetaBadge extends StatelessWidget {
  const _MetaBadge({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: ConectaColors.surfaceElevated,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: ConectaColors.surfaceBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: ConectaColors.accentCyan),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              fontSize: 12.5,
              color: ConectaColors.textPrimary,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
