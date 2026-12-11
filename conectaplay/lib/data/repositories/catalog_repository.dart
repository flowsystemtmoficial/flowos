import '../models/channel_item.dart';
import '../models/media_item.dart';
import '../models/series_models.dart';

abstract interface class CatalogRepository {
  Future<List<String>> getCategories();
  Future<List<MediaItem>> getMovies();
  Future<List<SeriesItem>> getSeries();
  Future<List<ChannelItem>> getChannels();
}
