import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:flow_os/core/theme/design_tokens.dart';
import 'package:flow_os/features/imobgrowth/data/imob_theme_mode.dart';

/// Cores e cantos do app do corretor. Vêm do Design System (Triforce › ImobGrowth › Marca);
/// sem nada salvo, o escuro é o visual de sempre do app.
@immutable
class ImobPalette extends ThemeExtension<ImobPalette> {
  final Color bg;
  final Color surface;
  final Color surfaceAlt;
  final Color border;
  final Color text;
  final Color textSec;
  final Color success;
  final Color danger;

  /// Verde para texto sobre fundo ou superfície.
  final Color successText;

  /// Fim do degradê da barra lateral.
  final Color navEnd;

  /// Cor de erro salva; nula = padrão do Material.
  final Color? error;
  final String headingFont;
  final String bodyFont;
  final Map<String, int> radius;

  const ImobPalette({
    required this.bg,
    required this.surface,
    required this.surfaceAlt,
    required this.border,
    required this.text,
    required this.textSec,
    required this.success,
    required this.danger,
    required this.successText,
    required this.navEnd,
    this.error,
    this.headingFont = '',
    this.bodyFont = '',
    this.radius = const {},
  });

  static const dark = ImobPalette(
    bg: Color(0xFF0B0F17),
    surface: Color(0xFF121826),
    surfaceAlt: Color(0xFF1A2233),
    border: Color(0xFF243047),
    text: Colors.white,
    textSec: Color(0xFF94A3B8),
    success: Color(0xFF065F46),
    danger: Color(0xFFB91C1C),
    successText: Color(0xFF34D399),
    navEnd: Color(0xFF0D121D),
  );

  static const light = ImobPalette(
    bg: Color(0xFFF5F7FA),
    surface: Color(0xFFFFFFFF),
    surfaceAlt: Color(0xFFEDF1F7),
    border: Color(0xFFE2E8F0),
    text: Color(0xFF0F172A),
    textSec: Color(0xFF5B6778),
    success: Color(0xFF047857),
    danger: Color(0xFFB91C1C),
    successText: Color(0xFF047857),
    navEnd: Color(0xFFF1F4F9),
  );

  factory ImobPalette.from(DesignTokens? tokens, Brightness brightness) {
    final d = brightness == Brightness.light ? light : dark;
    if (tokens == null) return d;
    final text = tokens.color('text') ?? d.text;
    final surface = tokens.color('surface');
    return ImobPalette(
      bg: tokens.color('background') ?? d.bg,
      surface: surface ?? d.surface,
      surfaceAlt: surface == null ? d.surfaceAlt : Color.alphaBlend(text.withValues(alpha: 0.05), surface),
      border: tokens.color('border') ?? d.border,
      text: text,
      textSec: tokens.color('textMuted') ?? d.textSec,
      success: tokens.color('success') ?? d.success,
      danger: tokens.color('danger') ?? d.danger,
      successText: d.successText,
      navEnd: tokens.color('background') ?? d.navEnd,
      error: tokens.color('danger'),
      headingFont: tokens.headingFont,
      bodyFont: tokens.bodyFont,
      radius: tokens.radius,
    );
  }

  double card(double fallback) => radius['card']?.toDouble() ?? fallback;
  double button(double fallback) => radius['button']?.toDouble() ?? fallback;
  double input(double fallback) => radius['input']?.toDouble() ?? fallback;

  @override
  ImobPalette copyWith() => this;

  @override
  ImobPalette lerp(ImobPalette? other, double t) => other == null || t < 0.5 ? this : other;
}

extension ImobPaletteContext on BuildContext {
  ImobPalette get imob => Theme.of(this).extension<ImobPalette>() ?? ImobPalette.dark;
}

/// Fontes em uso pelo `imobText`, que não recebe contexto. Atualizadas por [imobApplyPalette].
class ImobFonts {
  ImobFonts._();
  static const _fallback = 'Plus Jakarta Sans';
  static String heading = _fallback;
  static String body = _fallback;
}

/// Coloca a paleta no tema e faz o texto padrão usar a cor principal (o Design System
/// pinta o `bodyMedium` com o texto secundário).
ThemeData imobApplyPalette(ThemeData base, ImobPalette p) {
  ImobFonts.heading = p.headingFont.isEmpty ? ImobFonts._fallback : p.headingFont;
  ImobFonts.body = p.bodyFont.isEmpty ? ImobFonts._fallback : p.bodyFont;
  return base.copyWith(
    extensions: [...base.extensions.values.where((e) => e is! ImobPalette), p],
    textTheme: base.textTheme.apply(bodyColor: p.text, displayColor: p.text),
  );
}

/// O app do corretor está no modo claro? Vale a escolha dele; sem escolha, o modo da marca.
bool imobIsLight(WidgetRef ref) => ref.watch(imobBrightnessProvider) == Brightness.light;

/// Tema das telas do corretor, com a cor de destaque [accent].
class ImobThemeScope extends StatelessWidget {
  final Color accent;
  final Widget child;
  const ImobThemeScope({super.key, required this.accent, required this.child});

  @override
  Widget build(BuildContext context) {
    final p = context.imob;
    final base = imobApplyPalette(Theme.of(context), p);
    final onAccent = accent.computeLuminance() > 0.5 ? const Color(0xFF0B0F17) : Colors.white;
    final scheme = (base.brightness == Brightness.light ? const ColorScheme.light() : const ColorScheme.dark()).copyWith(
      primary: accent,
      onPrimary: onAccent,
      secondary: accent,
      onSecondary: onAccent,
      surface: p.surface,
      onSurface: p.text,
      onSurfaceVariant: p.textSec,
      outline: p.border,
      outlineVariant: p.border,
      error: p.error,
    );
    return Theme(
      data: base.copyWith(
        scaffoldBackgroundColor: p.bg,
        colorScheme: scheme,
        appBarTheme: AppBarTheme(backgroundColor: p.bg, foregroundColor: p.text),
        snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
      ),
      child: child,
    );
  }
}
