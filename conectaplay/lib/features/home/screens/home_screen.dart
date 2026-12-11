import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme.dart';
import '../../../core/constants/app_env.dart';
import '../../../core/widgets/conectaplay_logo.dart';
import '../../../core/widgets/media_card.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/state_views.dart';
import '../../../data/models/media_item.dart';
import '../../../data/models/playback_request.dart';
import '../../../data/models/series_models.dart';
import '../../favorites/providers/favorites_provider.dart';
import '../../player/providers/watch_progress_provider.dart';
import '../providers/catalog_providers.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  String _selectedCategory = 'Todos';

  @override
  Widget build(BuildContext context) {
    final moviesAsync = ref.watch(moviesProvider);
    final seriesAsync = ref.watch(seriesProvider);
    final categoriesAsync = ref.watch(categoriesProvider);
    final favorites = ref.watch(favoritesProvider);
    final savedProgress = ref.watch(watchProgressProvider);

    return Scaffold(
      appBar: AppBar(
        title: const ConectaplayLogo(size: 32),
        actions: [
          if (AppEnv.isDemo)
            Padding(
              padding: const EdgeInsets.only(right: 14),
              child: Chip(
                label: const Text(
                  'DEMO',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: ConectaColors.accentCyan,
                  ),
                ),
                backgroundColor:
                    ConectaColors.primaryPurple.withValues(alpha: 0.2),
                side: BorderSide(
                  color: ConectaColors.primaryPurple.withValues(alpha: 0.5),
                ),
              ),
            ),
        ],
      ),
      body: moviesAsync.when(
        loading: () =>
            const LoadingStateView(message: 'Carregando catálogo ConectaPlay...'),
        error: (err, _) => ErrorStateView(
          message: err.toString(),
          onRetry: () {
            ref.invalidate(moviesProvider);
            ref.invalidate(seriesProvider);
          },
        ),
        data: (rawMovies) {
          final movies = rawMovies
              .map(
                (m) => m.copyWith(
                  watchProgress: savedProgress[m.id] ?? m.watchProgress,
                ),
              )
              .toList();
          final series = seriesAsync.valueOrNull ?? <SeriesItem>[];
          final categories =
              categoriesAsync.valueOrNull ?? const <String>['Todos'];

          final filteredMovies = _selectedCategory == 'Todos'
              ? movies
              : movies
                  .where((m) => m.category == _selectedCategory)
                  .toList();
          final filteredSeries = _selectedCategory == 'Todos'
              ? series
              : series
                  .where((s) => s.category == _selectedCategory)
                  .toList();

          final featuredMovie = movies.firstWhere(
            (m) => m.isFeatured,
            orElse: () => movies.first,
          );
          final continueWatching =
              movies.where((m) => m.watchProgress > 0).toList();
          final recentMovies = movies.where((m) => m.isRecent).toList();

          return RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(moviesProvider);
              ref.invalidate(seriesProvider);
              await ref.read(moviesProvider.future);
            },
            child: ListView(
              padding: const EdgeInsets.only(bottom: 28),
              children: [
                _HeroBanner(
                  movie: featuredMovie,
                  isFavorite: favorites.contains(featuredMovie.id),
                  onPlay: () => context.push(
                    '/player',
                    extra: PlaybackRequest(
                      contentId: featuredMovie.id,
                      title: featuredMovie.title,
                      subtitle:
                          '${featuredMovie.category} • ${featuredMovie.year}',
                      videoUrl: featuredMovie.videoUrl,
                    ),
                  ),
                  onDetails: () => context.push(
                    '/movies/${featuredMovie.id}',
                    extra: featuredMovie,
                  ),
                  onToggleFavorite: () => ref
                      .read(favoritesProvider.notifier)
                      .toggle(featuredMovie.id),
                ),
                const SizedBox(height: 20),
                const SectionHeader(title: 'Categorias'),
                const SizedBox(height: 10),
                SizedBox(
                  height: 40,
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    scrollDirection: Axis.horizontal,
                    itemCount: categories.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (context, index) {
                      final cat = categories[index];
                      final selected = cat == _selectedCategory;
                      return ChoiceChip(
                        label: Text(cat),
                        selected: selected,
                        onSelected: (_) {
                          setState(() => _selectedCategory = cat);
                        },
                      );
                    },
                  ),
                ),
                if (continueWatching.isNotEmpty) ...[
                  const SizedBox(height: 24),
                  const SectionHeader(title: 'Continuar Assistindo'),
                  const SizedBox(height: 12),
                  _MoviesHorizontalList(
                    movies: continueWatching,
                    favorites: favorites,
                    onToggleFavorite: (id) =>
                        ref.read(favoritesProvider.notifier).toggle(id),
                  ),
                ],
                const SizedBox(height: 24),
                SectionHeader(
                  title: 'Filmes em Destaque',
                  actionLabel: 'Ver todos',
                  onAction: () => context.go('/movies'),
                ),
                const SizedBox(height: 12),
                if (filteredMovies.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    child: Text(
                      'Nenhum filme nesta categoria no momento.',
                      style: TextStyle(color: ConectaColors.textSecondary),
                    ),
                  )
                else
                  _MoviesHorizontalList(
                    movies: filteredMovies,
                    favorites: favorites,
                    onToggleFavorite: (id) =>
                        ref.read(favoritesProvider.notifier).toggle(id),
                  ),
                const SizedBox(height: 24),
                SectionHeader(
                  title: 'Séries em Destaque',
                  actionLabel: 'Ver todas',
                  onAction: () => context.go('/series'),
                ),
                const SizedBox(height: 12),
                if (filteredSeries.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    child: Text(
                      'Nenhuma série nesta categoria no momento.',
                      style: TextStyle(color: ConectaColors.textSecondary),
                    ),
                  )
                else
                  SizedBox(
                    height: 270,
                    child: ListView.separated(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      scrollDirection: Axis.horizontal,
                      itemCount: filteredSeries.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 12),
                      itemBuilder: (context, index) {
                        final item = filteredSeries[index];
                        return MediaPosterCard(
                          title: item.title,
                          subtitle:
                              '${item.seasons.length} temp. • ${item.category}',
                          badge: '${item.year}',
                          accentColors: item.accentColors,
                          icon: Icons.tv_rounded,
                          isFavorite: favorites.contains(item.id),
                          onToggleFavorite: () =>
                              ref.read(favoritesProvider.notifier).toggle(item.id),
                          onTap: () => context.push(
                            '/series/${item.id}',
                            extra: item,
                          ),
                        );
                      },
                    ),
                  ),
                if (recentMovies.isNotEmpty) ...[
                  const SizedBox(height: 24),
                  const SectionHeader(title: 'Adicionados Recentemente'),
                  const SizedBox(height: 12),
                  _MoviesHorizontalList(
                    movies: recentMovies,
                    favorites: favorites,
                    onToggleFavorite: (id) =>
                        ref.read(favoritesProvider.notifier).toggle(id),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

class _HeroBanner extends StatelessWidget {
  const _HeroBanner({
    required this.movie,
    required this.isFavorite,
    required this.onPlay,
    required this.onDetails,
    required this.onToggleFavorite,
  });

  final MediaItem movie;
  final bool isFavorite;
  final VoidCallback onPlay;
  final VoidCallback onDetails;
  final VoidCallback onToggleFavorite;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: ConectaColors.surfaceBorder),
        gradient: LinearGradient(
          colors: [
            movie.accentColors.first.withValues(alpha: 0.9),
            movie.accentColors.last.withValues(alpha: 0.78),
            ConectaColors.surface,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.4),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              'DESTAQUE • ${movie.category.toUpperCase()}',
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: ConectaColors.accentCyan,
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            movie.title,
            style: const TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '${movie.year} • ${movie.durationLabel} • Classificação ${movie.rating}',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.85),
              fontSize: 12.5,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            movie.description,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.9),
              fontSize: 13.5,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 18),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              ElevatedButton.icon(
                onPressed: onPlay,
                icon: const Icon(Icons.play_arrow_rounded),
                label: const Text('Assistir'),
              ),
              OutlinedButton.icon(
                onPressed: onDetails,
                style: OutlinedButton.styleFrom(
                  backgroundColor: Colors.black.withValues(alpha: 0.25),
                  side: BorderSide(color: Colors.white.withValues(alpha: 0.35)),
                ),
                icon: const Icon(Icons.info_outline_rounded),
                label: const Text('Detalhes'),
              ),
              IconButton.filledTonal(
                onPressed: onToggleFavorite,
                style: IconButton.styleFrom(
                  backgroundColor: Colors.black.withValues(alpha: 0.3),
                ),
                icon: Icon(
                  isFavorite
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  color: isFavorite ? ConectaColors.accentPurple : Colors.white,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MoviesHorizontalList extends StatelessWidget {
  const _MoviesHorizontalList({
    required this.movies,
    required this.favorites,
    required this.onToggleFavorite,
  });

  final List<MediaItem> movies;
  final Set<String> favorites;
  final ValueChanged<String> onToggleFavorite;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 270,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        scrollDirection: Axis.horizontal,
        itemCount: movies.length,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (context, index) {
          final movie = movies[index];
          return MediaPosterCard(
            title: movie.title,
            subtitle: '${movie.year} • ${movie.category}',
            badge: movie.durationLabel,
            progress: movie.watchProgress > 0 ? movie.watchProgress : null,
            accentColors: movie.accentColors,
            isFavorite: favorites.contains(movie.id),
            onToggleFavorite: () => onToggleFavorite(movie.id),
            onTap: () => context.push('/movies/${movie.id}', extra: movie),
          );
        },
      ),
    );
  }
}
