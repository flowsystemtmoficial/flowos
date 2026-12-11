import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/widgets/media_card.dart';
import '../../../core/widgets/state_views.dart';
import '../../favorites/providers/favorites_provider.dart';
import '../../home/providers/catalog_providers.dart';

class SeriesScreen extends ConsumerStatefulWidget {
  const SeriesScreen({super.key});

  @override
  ConsumerState<SeriesScreen> createState() => _SeriesScreenState();
}

class _SeriesScreenState extends ConsumerState<SeriesScreen> {
  String _selectedCategory = 'Todos';

  @override
  Widget build(BuildContext context) {
    final seriesAsync = ref.watch(seriesProvider);
    final categoriesAsync = ref.watch(categoriesProvider);
    final favorites = ref.watch(favoritesProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Séries')),
      body: seriesAsync.when(
        loading: () => const LoadingStateView(message: 'Carregando séries...'),
        error: (err, _) => ErrorStateView(
          message: err.toString(),
          onRetry: () => ref.invalidate(seriesProvider),
        ),
        data: (seriesList) {
          final categories =
              categoriesAsync.valueOrNull ?? const <String>['Todos'];
          final filtered = _selectedCategory == 'Todos'
              ? seriesList
              : seriesList
                  .where((s) => s.category == _selectedCategory)
                  .toList();

          return Column(
            children: [
              SizedBox(
                height: 44,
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
                        icon: Icons.tv_off_rounded,
                        title: 'Nenhuma série nesta categoria',
                        subtitle: 'Selecione outra categoria para explorar.',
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
                              final item = filtered[index];
                              return MediaPosterCard(
                                width: double.infinity,
                                height: 210,
                                title: item.title,
                                subtitle:
                                    '${item.seasons.length} temp. • ${item.totalEpisodes} ep.',
                                badge: '${item.year}',
                                icon: Icons.tv_rounded,
                                accentColors: item.accentColors,
                                isFavorite: favorites.contains(item.id),
                                onToggleFavorite: () => ref
                                    .read(favoritesProvider.notifier)
                                    .toggle(item.id),
                                onTap: () => context.push(
                                  '/series/${item.id}',
                                  extra: item,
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
