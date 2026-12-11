import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme.dart';
import '../../../core/widgets/media_card.dart';
import '../../../core/widgets/state_views.dart';
import '../../home/providers/catalog_providers.dart';
import '../providers/favorites_provider.dart';

class FavoritesScreen extends ConsumerWidget {
  const FavoritesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final favoriteIds = ref.watch(favoritesProvider);
    final moviesAsync = ref.watch(moviesProvider);
    final seriesAsync = ref.watch(seriesProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Favoritos')),
      body: moviesAsync.when(
        loading: () => const LoadingStateView(message: 'Carregando favoritos...'),
        error: (err, _) => ErrorStateView(
          message: err.toString(),
          onRetry: () {
            ref.invalidate(moviesProvider);
            ref.invalidate(seriesProvider);
          },
        ),
        data: (movies) {
          final series = seriesAsync.valueOrNull ?? [];
          final favMovies =
              movies.where((m) => favoriteIds.contains(m.id)).toList();
          final favSeries =
              series.where((s) => favoriteIds.contains(s.id)).toList();

          if (favMovies.isEmpty && favSeries.isEmpty) {
            return EmptyStateView(
              icon: Icons.favorite_border_rounded,
              title: 'Sua lista está vazia',
              subtitle:
                  'Toque no coração em filmes ou séries para salvar seus conteúdos favoritos aqui.',
              actionLabel: 'Explorar catálogo',
              onAction: () => context.go('/home'),
            );
          }

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (favMovies.isNotEmpty) ...[
                const Text(
                  'Filmes Favoritos',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: ConectaColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 14,
                  runSpacing: 16,
                  children: favMovies
                      .map(
                        (movie) => MediaPosterCard(
                          title: movie.title,
                          subtitle: '${movie.year} • ${movie.category}',
                          badge: movie.durationLabel,
                          accentColors: movie.accentColors,
                          isFavorite: true,
                          onToggleFavorite: () => ref
                              .read(favoritesProvider.notifier)
                              .toggle(movie.id),
                          onTap: () => context.push(
                            '/movies/${movie.id}',
                            extra: movie,
                          ),
                        ),
                      )
                      .toList(),
                ),
                const SizedBox(height: 24),
              ],
              if (favSeries.isNotEmpty) ...[
                const Text(
                  'Séries Favoritas',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: ConectaColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 14,
                  runSpacing: 16,
                  children: favSeries
                      .map(
                        (item) => MediaPosterCard(
                          title: item.title,
                          subtitle:
                              '${item.seasons.length} temp. • ${item.category}',
                          badge: '${item.year}',
                          icon: Icons.tv_rounded,
                          accentColors: item.accentColors,
                          isFavorite: true,
                          onToggleFavorite: () => ref
                              .read(favoritesProvider.notifier)
                              .toggle(item.id),
                          onTap: () => context.push(
                            '/series/${item.id}',
                            extra: item,
                          ),
                        ),
                      )
                      .toList(),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}
