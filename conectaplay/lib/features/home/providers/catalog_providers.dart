import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/storage/preferences_service.dart';
import '../../../data/models/channel_item.dart';
import '../../../data/models/media_item.dart';
import '../../../data/models/series_models.dart';
import '../../../data/repositories/catalog_repository.dart';
import '../../../data/repositories/demo_catalog_repository.dart';

final preferencesServiceProvider = Provider<PreferencesService>(
  (ref) => PreferencesService(),
);

final catalogRepositoryProvider = Provider<CatalogRepository>(
  (ref) => DemoCatalogRepository(),
);

final categoriesProvider = FutureProvider<List<String>>((ref) async {
  return ref.watch(catalogRepositoryProvider).getCategories();
});

final moviesProvider = FutureProvider<List<MediaItem>>((ref) async {
  return ref.watch(catalogRepositoryProvider).getMovies();
});

final seriesProvider = FutureProvider<List<SeriesItem>>((ref) async {
  return ref.watch(catalogRepositoryProvider).getSeries();
});

final channelsProvider = FutureProvider<List<ChannelItem>>((ref) async {
  return ref.watch(catalogRepositoryProvider).getChannels();
});
