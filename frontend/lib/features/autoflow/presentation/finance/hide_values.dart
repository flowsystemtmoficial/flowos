import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/format.dart';

const _key = 'autoflow_hide_values';

class HideValuesNotifier extends StateNotifier<bool> {
  HideValuesNotifier() : super(false) {
    SharedPreferences.getInstance().then((prefs) {
      if (mounted) state = prefs.getBool(_key) ?? false;
    });
  }

  Future<void> toggle() async {
    state = !state;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_key, state);
  }
}

final hideValuesProvider = StateNotifierProvider<HideValuesNotifier, bool>((ref) => HideValuesNotifier());

/// Formata dinheiro respeitando o botão de esconder valores.
final moneyProvider = Provider<String Function(num)>(
  (ref) => ref.watch(hideValuesProvider) ? (_) => 'R\$ ••••' : formatCurrency,
);
