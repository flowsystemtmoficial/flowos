import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/repositories/favorites_repository.dart';
import '../../home/providers/catalog_providers.dart';

final favoritesRepositoryProvider = Provider<FavoritesRepository>(
  (ref) => FavoritesRepository(ref.watch(preferencesServiceProvider)),
);

class FavoritesNotifier extends StateNotifier<Set<String>> {
  FavoritesNotifier(this._repository) : super(<String>{}) {
    _load();
  }

  final FavoritesRepository _repository;

  Future<void> _load() async {
    final ids = await _repository.getFavoriteIds();
    state = ids.toSet();
  }

  Future<void> toggle(String contentId) async {
    final updated = Set<String>.from(state);
    if (updated.contains(contentId)) {
      updated.remove(contentId);
    } else {
      updated.add(contentId);
    }
    state = updated;
    await _repository.saveFavoriteIds(updated.toList());
  }

  bool isFavorite(String contentId) => state.contains(contentId);
}

final favoritesProvider = StateNotifierProvider<FavoritesNotifier, Set<String>>(
  (ref) => FavoritesNotifier(ref.watch(favoritesRepositoryProvider)),
);
