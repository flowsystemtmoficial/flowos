import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/widgets/media_card.dart';
import '../../../core/widgets/state_views.dart';
import '../../favorites/providers/favorites_provider.dart';
import '../../home/providers/catalog_providers.dart';

class MoviesScreen extends ConsumerStatefulWidget {
  const MoviesScreen({super.key});

  @override
  ConsumerState<MoviesScreen> createState() => _MoviesScreenState();
}

class _MoviesScreenState extends ConsumerState<MoviesScreen> {
  String _selectedCategory = 'Todos';
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final moviesAsync = ref.watch(moviesProvider);
    final categoriesAsync = ref.watch(categoriesProvider);
    final favorites = ref.watch(favoritesProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Filmes')),
      body: moviesAsync.when(
        loading: () => const LoadingStateView(message: 'Carregando filmes...'),
        error: (err, _) => ErrorStateView(
          message: err.toString(),
          onRetry: () => ref.invalidate(moviesProvider),
        ),
        data: (movies) {
          final categories =
              categoriesAsync.valueOrNull ?? const <String>['Todos'];
          final filtered = movies.where((movie) {
            final matchesCat = _selectedCategory == 'Todos' ||
                movie.category == _selectedCategory;
            final matchesQuery = _query.isEmpty ||
                movie.title.toLowerCase().contains(_query.toLowerCase());
            return matchesCat && matchesQuery;
          }).toList();

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                child: TextField(
                  onChanged: (value) => setState(() => _query = value),
                  decoration: const InputDecoration(
                    hintText: 'Buscar filme...',
                    prefixIcon: Icon(Icons.search_rounded),
                  ),
                ),
              ),
              SizedBox(
                height: 40,
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  scrollDirection: Axis.horizontal,
                  itemCount: categories.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (context, index) {
                    final cat = categories[index];
                    return ChoiceChip(
                      label: Text(cat),
                      selected: cat == _selectedCategory,
                      onSelected: (_) => setState(() => _selectedCategory = cat),
                    );
                  },
                ),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: filtered.isEmpty
                    ? const EmptyStateView(
                        icon: Icons.movie_filter_outlined,
                        title: 'Nenhum filme encontrado',
                        subtitle:
                            'Tente limpar a busca ou escolher outra categoria.',
                      )
                    : LayoutBuilder(
                        builder: (context, constraints) {
                          final crossAxisCount =
                              (constraints.maxWidth / 165).floor().clamp(2, 5);
                          return GridView.builder(
                            padding: const EdgeInsets.all(16),
                            gridDelegate:
                                SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: crossAxisCount,
                              mainAxisSpacing: 16,
                              crossAxisSpacing: 14,
                              childAspectRatio: 0.56,
                            ),
                            itemCount: filtered.length,
                            itemBuilder: (context, index) {
                              final movie = filtered[index];
                              return MediaPosterCard(
                                width: double.infinity,
                                height: 210,
                                title: movie.title,
                                subtitle: '${movie.year} • ${movie.category}',
                                badge: movie.durationLabel,
                                accentColors: movie.accentColors,
                                isFavorite: favorites.contains(movie.id),
                                onToggleFavorite: () => ref
                                    .read(favoritesProvider.notifier)
                                    .toggle(movie.id),
                                onTap: () => context.push(
                                  '/movies/${movie.id}',
                                  extra: movie,
                                ),
                              );
                            },
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}
