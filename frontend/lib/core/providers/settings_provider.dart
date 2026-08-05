import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SettingsState {
  final int tableCount;
  final bool enableServiceFee;

  SettingsState({
    required this.tableCount,
    required this.enableServiceFee,
  });

  SettingsState copyWith({
    int? tableCount,
    bool? enableServiceFee,
  }) {
    return SettingsState(
      tableCount: tableCount ?? this.tableCount,
      enableServiceFee: enableServiceFee ?? this.enableServiceFee,
    );
  }
}

class SettingsNotifier extends AsyncNotifier<SettingsState> {
  static const _tableCountKey = 'grillflow_table_count';
  static const _serviceFeeKey = 'grillflow_service_fee';

  @override
  Future<SettingsState> build() async {
    final prefs = await SharedPreferences.getInstance();
    final count = prefs.getInt(_tableCountKey) ?? 12; // 12 é o padrão
    final hasServiceFee = prefs.getBool(_serviceFeeKey) ?? true; // Padrão: true
    return SettingsState(tableCount: count, enableServiceFee: hasServiceFee);
  }

  Future<void> setTableCount(int count) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_tableCountKey, count);
    
    if (state is AsyncData) {
      state = AsyncValue.data(state.value!.copyWith(tableCount: count));
    } else {
      state = AsyncValue.data(SettingsState(tableCount: count, enableServiceFee: true));
    }
  }

  Future<void> setServiceFeeEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_serviceFeeKey, enabled);
    
    if (state is AsyncData) {
      state = AsyncValue.data(state.value!.copyWith(enableServiceFee: enabled));
    }
  }
}

final settingsProvider = AsyncNotifierProvider<SettingsNotifier, SettingsState>(
  () => SettingsNotifier(),
);
