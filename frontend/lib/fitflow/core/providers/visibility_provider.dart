import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Notifier que gerencia a visibilidade de valores financeiros sensíveis.
class VisibilityNotifier extends AsyncNotifier<bool> {
  static const _hideValuesKey = 'hide_values';

  @override
  Future<bool> build() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_hideValuesKey) ?? false;
    } catch (e) {
      debugPrint('Erro ao carregar preferências de visibilidade: $e');
      return false;
    }
  }

  Future<void> toggleVisibility() async {
    final currentValue = state.valueOrNull ?? false;
    final newValue = !currentValue;
    state = AsyncData(newValue);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_hideValuesKey, newValue);
    } catch (e) {
      debugPrint('Erro ao salvar preferências de visibilidade: $e');
    }
  }
}

/// Provider global que expõe o estado de visibilidade de valores.
final visibilityProvider =
    AsyncNotifierProvider<VisibilityNotifier, bool>(VisibilityNotifier.new);

/// Provider de conveniência que retorna diretamente o bool (false enquanto carrega).
final hideValuesProvider = Provider<bool>((ref) {
  return ref.watch(visibilityProvider).valueOrNull ?? false;
});
