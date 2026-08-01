import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SettingsState {
  final int tableCount;

  SettingsState({required this.tableCount});

  SettingsState copyWith({int? tableCount}) {
    return SettingsState(
      tableCount: tableCount ?? this.tableCount,
    );
  }
}

class SettingsNotifier extends AsyncNotifier<SettingsState> {
  static const _tableCountKey = 'grillflow_table_count';

  @override
  Future<SettingsState> build() async {
    final prefs = await SharedPreferences.getInstance();
    final count = prefs.getInt(_tableCountKey) ?? 12; // 12 é o padrão
    return SettingsState(tableCount: count);
  }

  Future<void> setTableCount(int count) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_tableCountKey, count);
    
    if (state is AsyncData) {
      state = AsyncValue.data(state.value!.copyWith(tableCount: count));
    } else {
      state = AsyncValue.data(SettingsState(tableCount: count));
    }
  }
}

final settingsProvider = AsyncNotifierProvider<SettingsNotifier, SettingsState>(
  () => SettingsNotifier(),
);
