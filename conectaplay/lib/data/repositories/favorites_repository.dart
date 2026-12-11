import '../../core/storage/preferences_service.dart';

class FavoritesRepository {
  FavoritesRepository(this._preferences);

  final PreferencesService _preferences;

  Future<List<String>> getFavoriteIds() => _preferences.loadFavoriteIds();

  Future<void> saveFavoriteIds(List<String> ids) =>
      _preferences.saveFavoriteIds(ids);
}
