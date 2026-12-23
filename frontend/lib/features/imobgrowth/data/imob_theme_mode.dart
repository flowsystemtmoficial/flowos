import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:flow_os/core/config/app_config.dart';
import 'package:flow_os/core/theme/design_tokens.dart';
import 'package:flow_os/features/imobgrowth/data/imob_runtime_config.dart';

/// Tema escolhido pelo corretor, salvo no aparelho.
class ImobThemePrefs {
  ImobThemePrefs._();
  static const _key = 'imobgrowth_theme_mode';

  /// Nulo = nunca escolheu (vale o tema da marca).
  static ThemeMode? cached;

  static Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      cached = ThemeMode.values.asNameMap()[prefs.getString(_key)];
    } catch (_) {}
  }

  static Future<void> save(ThemeMode mode) async {
    cached = mode;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, mode.name);
    } catch (_) {}
  }
}

final imobThemeChoiceProvider = StateProvider<ThemeMode?>((ref) => ImobThemePrefs.cached);

/// Brilho do sistema, para o modo Automático. Atualizado pelo `FlowOSApp`.
final imobPlatformBrightnessProvider =
    StateProvider<Brightness>((ref) => WidgetsBinding.instance.platformDispatcher.platformBrightness);

/// Modo que a marca pede, sem a escolha do corretor.
final imobBrandBrightnessProvider = Provider<Brightness>((ref) {
  final runtime = ref.watch(imobRuntimeConfigProvider);
  if (runtime != null) return runtime.isLight ? Brightness.light : Brightness.dark;
  return ref.watch(designTokensProvider)?.mode == 'light' ? Brightness.light : Brightness.dark;
});

/// Modo efetivo do app do corretor.
final imobBrightnessProvider = Provider<Brightness>((ref) {
  final brand = ref.watch(imobBrandBrightnessProvider);
  // No Triforce (modo admin) a preferência do corretor não se aplica.
  if (ref.watch(appConfigProvider).flavor != Flavor.imobgrowth) return brand;
  return switch (ref.watch(imobThemeChoiceProvider)) {
    null => brand,
    ThemeMode.light => Brightness.light,
    ThemeMode.dark => Brightness.dark,
    ThemeMode.system => ref.watch(imobPlatformBrightnessProvider),
  };
});
