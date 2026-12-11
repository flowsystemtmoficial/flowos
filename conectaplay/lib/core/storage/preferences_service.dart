import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../constants/app_constants.dart';

/// Armazenamento local apenas para preferências não sensíveis
/// (favoritos e progresso de reprodução).
class PreferencesService {
  PreferencesService({SharedPreferences? prefs}) : _prefsOverride = prefs;

  final SharedPreferences? _prefsOverride;

  Future<SharedPreferences> get _prefs async =>
      _prefsOverride ?? await SharedPreferences.getInstance();

  Future<List<String>> loadFavoriteIds() async {
    final prefs = await _prefs;
    return prefs.getStringList(AppConstants.prefsFavoritesKey) ?? <String>[];
  }

  Future<void> saveFavoriteIds(List<String> ids) async {
    final prefs = await _prefs;
    await prefs.setStringList(AppConstants.prefsFavoritesKey, ids);
  }

  Future<Map<String, double>> loadContinueWatchingProgress() async {
    final prefs = await _prefs;
    final raw = prefs.getString(AppConstants.prefsContinueWatchingKey);
    if (raw == null || raw.isEmpty) return <String, double>{};
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return decoded.map(
        (key, value) => MapEntry(key, (value as num).toDouble().clamp(0.0, 1.0)),
      );
    } catch (_) {
      return <String, double>{};
    }
  }

  Future<void> saveContinueWatchingProgress(Map<String, double> progress) async {
    final prefs = await _prefs;
    await prefs.setString(
      AppConstants.prefsContinueWatchingKey,
      jsonEncode(progress),
    );
  }
}
