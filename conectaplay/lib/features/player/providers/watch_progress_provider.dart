import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/storage/preferences_service.dart';
import '../../home/providers/catalog_providers.dart';

class WatchProgressNotifier extends StateNotifier<Map<String, double>> {
  WatchProgressNotifier(this._preferences) : super(<String, double>{}) {
    _load();
  }

  final PreferencesService _preferences;

  Future<void> _load() async {
    final saved = await _preferences.loadContinueWatchingProgress();
    if (mounted) {
      state = saved;
    }
  }

  double progressFor(String contentId) => state[contentId] ?? 0.0;

  Future<void> saveProgress(String contentId, double progress) async {
    final clamped = progress.clamp(0.0, 1.0);
    if (clamped <= 0.01) return;

    final updated = Map<String, double>.from(state);
    if (clamped >= 0.96) {
      updated.remove(contentId);
    } else {
      updated[contentId] = clamped;
    }
    state = updated;
    await _preferences.saveContinueWatchingProgress(updated);
  }
}

final watchProgressProvider =
    StateNotifierProvider<WatchProgressNotifier, Map<String, double>>(
  (ref) => WatchProgressNotifier(ref.watch(preferencesServiceProvider)),
);
