import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SettingsState {
  final int tableCount;
  final bool enableServiceFee;
  final bool enableIgnitionNotifications;
  final bool openMapOnLogin;

  SettingsState({
    required this.tableCount,
    required this.enableServiceFee,
    required this.enableIgnitionNotifications,
    required this.openMapOnLogin,
  });

  SettingsState copyWith({
    int? tableCount,
    bool? enableServiceFee,
    bool? enableIgnitionNotifications,
    bool? openMapOnLogin,
  }) {
    return SettingsState(
      tableCount: tableCount ?? this.tableCount,
      enableServiceFee: enableServiceFee ?? this.enableServiceFee,
      enableIgnitionNotifications: enableIgnitionNotifications ?? this.enableIgnitionNotifications,
      openMapOnLogin: openMapOnLogin ?? this.openMapOnLogin,
    );
  }
}

class SettingsNotifier extends AsyncNotifier<SettingsState> {
  static const _tableCountKey = 'grillflow_table_count';
  static const _serviceFeeKey = 'grillflow_service_fee';
  static const _ignitionNotificationsKey = 'tracker_ignition_notifications';
  static const _openMapOnLoginKey = 'tracker_open_map_on_login';

  @override
  Future<SettingsState> build() async {
    final prefs = await SharedPreferences.getInstance();
    final count = prefs.getInt(_tableCountKey) ?? 12; // 12 é o padrão
    final hasServiceFee = prefs.getBool(_serviceFeeKey) ?? true; // Padrão: true
    final hasIgnitionNotifications = prefs.getBool(_ignitionNotificationsKey) ?? true; // Padrão: true
    final shouldOpenMapOnLogin = prefs.getBool(_openMapOnLoginKey) ?? false; // Padrão: false
    return SettingsState(
      tableCount: count,
      enableServiceFee: hasServiceFee,
      enableIgnitionNotifications: hasIgnitionNotifications,
      openMapOnLogin: shouldOpenMapOnLogin,
    );
  }

  Future<void> setTableCount(int count) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_tableCountKey, count);
    
    if (state is AsyncData) {
      state = AsyncValue.data(state.value!.copyWith(tableCount: count));
    } else {
      state = AsyncValue.data(SettingsState(
        tableCount: count,
        enableServiceFee: true,
        enableIgnitionNotifications: true,
        openMapOnLogin: false,
      ));
    }
  }

  Future<void> setServiceFeeEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_serviceFeeKey, enabled);
    
    if (state is AsyncData) {
      state = AsyncValue.data(state.value!.copyWith(enableServiceFee: enabled));
    }
  }

  Future<void> setIgnitionNotificationsEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_ignitionNotificationsKey, enabled);
    
    if (state is AsyncData) {
      state = AsyncValue.data(state.value!.copyWith(enableIgnitionNotifications: enabled));
    }
  }

  Future<void> setOpenMapOnLoginEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_openMapOnLoginKey, enabled);
    
    if (state is AsyncData) {
      state = AsyncValue.data(state.value!.copyWith(openMapOnLogin: enabled));
    }
  }
}

final settingsProvider = AsyncNotifierProvider<SettingsNotifier, SettingsState>(
  () => SettingsNotifier(),
);
