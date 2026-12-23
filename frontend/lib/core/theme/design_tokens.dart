import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

/// Design System das aplicações (Triforce › Infraestruturas de IA › Marca).
///
/// Um padrão por infra ([DesignSystem.base]) e ajustes por aplicação ([DesignSystem.apps]).
/// Campo vazio herda do nível anterior; sem nada preenchido o app fica como está no código.
/// As listas abaixo são validadas também em `servidor/src/design_system.js`.
const kDesignColorKeys = <(String, String)>[
  ('primary', 'Primária'),
  ('secondary', 'Secundária'),
  ('background', 'Fundo'),
  ('surface', 'Superfície'),
  ('border', 'Borda'),
  ('text', 'Texto'),
  ('textMuted', 'Texto secundário'),
  ('success', 'Sucesso'),
  ('warning', 'Alerta'),
  ('danger', 'Erro'),
];

const kDesignRadiusKeys = <(String, String)>[
  ('button', 'Botões'),
  ('input', 'Campos'),
  ('card', 'Cartões'),
];

const kDesignFonts = <String>[
  'Inter',
  'Montserrat',
  'Poppins',
  'Roboto',
  'Manrope',
  'Outfit',
  'DM Sans',
  'Plus Jakarta Sans',
  'Space Grotesk',
  'Nunito',
  'Work Sans',
  'Sora',
];

/// Aplicação que lê o Design System: (infra salva, aplicação dentro dela).
typedef DesignTarget = ({String ecosystem, String app});

String designHex(Object? value) {
  final hex = '${value ?? ''}'.trim().replaceFirst('#', '').toUpperCase();
  return RegExp(r'^[0-9A-F]{6}$').hasMatch(hex) ? hex : '';
}

Color? designColorFromHex(String? hex) {
  final clean = designHex(hex);
  return clean.isEmpty ? null : Color(int.parse('FF$clean', radix: 16));
}

/// Preto ou branco, o que ler melhor sobre [color].
Color designOnColor(Color color) => color.computeLuminance() > 0.4 ? Colors.black : Colors.white;

@immutable
class DesignTokens {
  /// '' (padrão do app), 'dark' ou 'light'.
  final String mode;

  /// Chaves de [kDesignColorKeys] → hex de 6 dígitos. Só entram as preenchidas.
  final Map<String, String> colors;
  final String headingFont;
  final String bodyFont;

  /// Chaves de [kDesignRadiusKeys]. Só entram as preenchidas.
  final Map<String, int> radius;

  const DesignTokens({
    this.mode = '',
    this.colors = const {},
    this.headingFont = '',
    this.bodyFont = '',
    this.radius = const {},
  });

  static const empty = DesignTokens();

  bool get isEmpty => mode.isEmpty && colors.isEmpty && headingFont.isEmpty && bodyFont.isEmpty && radius.isEmpty;

  Color? color(String key) => designColorFromHex(colors[key]);

  factory DesignTokens.fromJson(Object? raw) {
    if (raw is! Map) return empty;
    final rawColors = raw['colors'] is Map ? raw['colors'] as Map : const {};
    final rawFonts = raw['fonts'] is Map ? raw['fonts'] as Map : const {};
    final rawRadius = raw['radius'] is Map ? raw['radius'] as Map : const {};

    String font(Object? v) {
      final name = '${v ?? ''}'.trim();
      return kDesignFonts.contains(name) ? name : '';
    }

    final mode = '${raw['mode'] ?? ''}';
    return DesignTokens(
      mode: mode == 'dark' || mode == 'light' ? mode : '',
      colors: {
        for (final (k, _) in kDesignColorKeys)
          if (designHex(rawColors[k]).isNotEmpty) k: designHex(rawColors[k]),
      },
      headingFont: font(rawFonts['heading']),
      bodyFont: font(rawFonts['body']),
      radius: {
        for (final (k, _) in kDesignRadiusKeys)
          if (num.tryParse('${rawRadius[k]}') case final n?) k: n.round().clamp(0, 32),
      },
    );
  }

  Map<String, dynamic> toJson() => {
        if (mode.isNotEmpty) 'mode': mode,
        if (colors.isNotEmpty) 'colors': colors,
        if (headingFont.isNotEmpty || bodyFont.isNotEmpty)
          'fonts': {
            if (headingFont.isNotEmpty) 'heading': headingFont,
            if (bodyFont.isNotEmpty) 'body': bodyFont,
          },
        if (radius.isNotEmpty) 'radius': radius,
      };

  /// [over] vence onde estiver preenchido.
  DesignTokens merge(DesignTokens over) => DesignTokens(
        mode: over.mode.isNotEmpty ? over.mode : mode,
        colors: {...colors, ...over.colors},
        headingFont: over.headingFont.isNotEmpty ? over.headingFont : headingFont,
        bodyFont: over.bodyFont.isNotEmpty ? over.bodyFont : bodyFont,
        radius: {...radius, ...over.radius},
      );

  DesignTokens copyWith({
    String? mode,
    Map<String, String>? colors,
    String? headingFont,
    String? bodyFont,
    Map<String, int>? radius,
  }) =>
      DesignTokens(
        mode: mode ?? this.mode,
        colors: colors ?? this.colors,
        headingFont: headingFont ?? this.headingFont,
        bodyFont: bodyFont ?? this.bodyFont,
        radius: radius ?? this.radius,
      );

  /// O que vale para um cliente white-label: ele mantém as cores primária e secundária, e as
  /// cores neutras só entram se o modo claro/escuro for o mesmo que o dele.
  DesignTokens forWhiteLabel(Brightness clientBrightness) {
    final sameMode = mode.isEmpty || mode == clientBrightness.name;
    return DesignTokens(
      colors: {
        if (sameMode)
          for (final e in colors.entries)
            if (e.key != 'primary' && e.key != 'secondary') e.key: e.value,
      },
      headingFont: headingFont,
      bodyFont: bodyFont,
      radius: radius,
    );
  }

  /// Força o modo [target]. As cores neutras salvas foram pensadas para o modo [base]:
  /// no outro modo elas saem e entram as padrão.
  DesignTokens forMode(Brightness target, Brightness base) {
    const neutrals = {'background', 'surface', 'border', 'text', 'textMuted'};
    return copyWith(
      mode: target.name,
      colors: target == base
          ? colors
          : {
              for (final e in colors.entries)
                if (!neutrals.contains(e.key)) e.key: e.value,
            },
    );
  }

  /// Aplica os tokens sobre o tema do app. Usado pelos apps e pelo preview do Triforce.
  ThemeData applyTo(ThemeData base) {
    if (isEmpty) return base;

    final brightness = mode.isEmpty ? base.brightness : (mode == 'light' ? Brightness.light : Brightness.dark);
    final switched = brightness != base.brightness;
    final light = brightness == Brightness.light;

    // Ao trocar o modo, as neutras do tema base não servem mais: completa com as do modo novo.
    Color? neutral(String key, Color onLight, Color onDark) => color(key) ?? (switched ? (light ? onLight : onDark) : null);

    final primary = color('primary');
    final secondary = color('secondary');
    final surface = neutral('surface', Colors.white, const Color(0xFF1F2833));
    final border = neutral('border', const Color(0xFFE5E7EB), const Color(0xFF1F2833));
    final text = neutral('text', const Color(0xFF121212), Colors.white);
    final muted = neutral('textMuted', const Color(0xFF555555), const Color(0xFFC5C6C7));
    final background = neutral('background', Colors.white, const Color(0xFF121212));

    final scheme = base.colorScheme.copyWith(
      brightness: brightness,
      primary: primary,
      onPrimary: primary == null ? null : designOnColor(primary),
      secondary: secondary ?? primary,
      surface: surface,
      onSurface: text,
      onSurfaceVariant: muted,
      outline: border,
      outlineVariant: border,
      error: color('danger'),
    );

    var textTheme = base.textTheme;
    if (bodyFont.isNotEmpty) textTheme = GoogleFonts.getTextTheme(bodyFont, textTheme);
    if (headingFont.isNotEmpty) {
      TextStyle? head(TextStyle? s) => s == null ? null : GoogleFonts.getFont(headingFont, textStyle: s);
      textTheme = textTheme.copyWith(
        displayLarge: head(textTheme.displayLarge),
        displayMedium: head(textTheme.displayMedium),
        displaySmall: head(textTheme.displaySmall),
        headlineLarge: head(textTheme.headlineLarge),
        headlineMedium: head(textTheme.headlineMedium),
        headlineSmall: head(textTheme.headlineSmall),
        titleLarge: head(textTheme.titleLarge),
      );
    }
    if (text != null) textTheme = textTheme.apply(bodyColor: text, displayColor: text);
    if (muted != null) {
      textTheme = textTheme.copyWith(
        bodyMedium: textTheme.bodyMedium?.copyWith(color: muted),
        bodySmall: textTheme.bodySmall?.copyWith(color: muted),
        titleMedium: textTheme.titleMedium?.copyWith(color: muted),
      );
    }

    RoundedRectangleBorder? shape(String key) {
      final r = radius[key];
      return r == null ? null : RoundedRectangleBorder(borderRadius: BorderRadius.circular(r.toDouble()));
    }

    final buttonShape = shape('button');

    // Os campos preenchidos sobrescrevem o estilo do tema; o resto continua como era.
    ButtonStyle? shaped(ButtonStyle? style) =>
        buttonShape == null ? style : ButtonStyle(shape: WidgetStatePropertyAll(buttonShape)).merge(style);
    final elevated = primary == null && buttonShape == null
        ? base.elevatedButtonTheme.style
        : ElevatedButton.styleFrom(
            backgroundColor: primary,
            foregroundColor: primary == null ? null : designOnColor(primary),
            shape: buttonShape,
          ).merge(base.elevatedButtonTheme.style);

    var inputs = base.inputDecorationTheme;
    final inputRadius = radius['input'];
    if (inputRadius != null || border != null || primary != null) {
      final current = inputs.enabledBorder;
      final currentOutline = current is OutlineInputBorder ? current : null;
      final corners = inputRadius != null
          ? BorderRadius.circular(inputRadius.toDouble())
          : currentOutline?.borderRadius ?? BorderRadius.circular(12);
      OutlineInputBorder outline(Color c, [double width = 1]) =>
          OutlineInputBorder(borderRadius: corners, borderSide: BorderSide(color: c, width: width));
      final idle = border ?? currentOutline?.borderSide.color ?? scheme.outline;
      inputs = inputs.copyWith(
        border: outline(idle),
        enabledBorder: outline(idle),
        focusedBorder: outline(primary ?? scheme.primary, 2),
        errorBorder: outline(scheme.error),
        focusedErrorBorder: outline(scheme.error, 2),
        fillColor: switched ? Colors.transparent : null,
        labelStyle: muted == null ? null : TextStyle(color: muted),
        hintStyle: muted == null ? null : TextStyle(color: muted),
        prefixIconColor: muted,
        suffixIconColor: muted,
      );
    }

    final cardShape = base.cardTheme.shape;
    final cardSide = border != null
        ? BorderSide(color: border)
        : (cardShape is RoundedRectangleBorder ? cardShape.side : BorderSide.none);
    final cardCorners = radius['card'] != null
        ? BorderRadius.circular(radius['card']!.toDouble())
        : (cardShape is RoundedRectangleBorder ? cardShape.borderRadius : BorderRadius.circular(16));

    // O FlowTheme deixa o Scaffold transparente e pinta o fundo no `app.dart`; isso é mantido.
    final paintsScaffold = base.scaffoldBackgroundColor != Colors.transparent;

    return base.copyWith(
      brightness: brightness,
      colorScheme: scheme,
      primaryColor: primary,
      scaffoldBackgroundColor: paintsScaffold ? background : null,
      textTheme: textTheme,
      appBarTheme: text == null
          ? base.appBarTheme
          : base.appBarTheme.copyWith(
              backgroundColor: paintsScaffold ? background : null,
              iconTheme: IconThemeData(color: text),
              titleTextStyle: (base.appBarTheme.titleTextStyle ?? textTheme.titleLarge)?.copyWith(color: text),
            ),
      cardTheme: base.cardTheme.copyWith(
        color: color('surface') ?? (switched ? surface : null),
        shape: RoundedRectangleBorder(borderRadius: cardCorners, side: cardSide),
      ),
      dialogTheme: base.dialogTheme.copyWith(backgroundColor: surface, shape: shape('card')),
      bottomSheetTheme: base.bottomSheetTheme.copyWith(backgroundColor: surface),
      elevatedButtonTheme: ElevatedButtonThemeData(style: elevated),
      filledButtonTheme: FilledButtonThemeData(style: shaped(base.filledButtonTheme.style)),
      outlinedButtonTheme: OutlinedButtonThemeData(style: shaped(base.outlinedButtonTheme.style)),
      textButtonTheme: TextButtonThemeData(style: shaped(base.textButtonTheme.style)),
      floatingActionButtonTheme: primary == null
          ? base.floatingActionButtonTheme
          : base.floatingActionButtonTheme.copyWith(backgroundColor: primary, foregroundColor: designOnColor(primary)),
      inputDecorationTheme: inputs,
    );
  }
}

@immutable
class DesignSystem {
  final DesignTokens base;
  final Map<String, DesignTokens> apps;
  const DesignSystem({this.base = DesignTokens.empty, this.apps = const {}});

  bool get isEmpty => base.isEmpty && apps.values.every((t) => t.isEmpty);

  DesignTokens resolve(String app) => base.merge(apps[app] ?? DesignTokens.empty);

  factory DesignSystem.fromJson(Object? raw) {
    if (raw is! Map) return const DesignSystem();
    final rawApps = raw['apps'] is Map ? raw['apps'] as Map : const {};
    return DesignSystem(
      base: DesignTokens.fromJson(raw['base']),
      apps: {
        for (final e in rawApps.entries)
          if (!DesignTokens.fromJson(e.value).isEmpty) '${e.key}': DesignTokens.fromJson(e.value),
      },
    );
  }

  Map<String, dynamic> toJson() => {
        'version': 1,
        'base': base.toJson(),
        'apps': {
          for (final e in apps.entries)
            if (!e.value.isEmpty) e.key: e.value.toJson(),
        },
      };
}

/// Tokens já resolvidos para o app em execução. Nulo = nada salvo.
final designTokensProvider = StateProvider<DesignTokens?>((ref) => null);
