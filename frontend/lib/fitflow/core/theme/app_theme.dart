import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppTheme {
  // ── Paleta padrão FitFlow ─────────────────────────────────
  // Usada como fallback quando nenhuma cor de cliente é fornecida.
  static const Color _defaultPrimary   = Color(0xFFFF6D00);
  static const Color _defaultSecondary = Color(0xFFFF8C00);

  // ── Cores estruturais (invariáveis por cliente) ───────────
  static const Color backgroundColor    = Color(0xFF000000);
  static const Color surfaceColor       = Color(0xFF09090B);
  static const Color borderColor        = Color(0xFF1F2937);
  static const Color textPrimaryColor   = Color(0xFFFFFFFF);
  static const Color textSecondaryColor = Color(0xFF9CA3AF);

  // ── Atalhos de cor para uso interno ──────────────────────
  // Mantidos para compatibilidade com código existente que
  // referencia AppTheme.primaryColor diretamente.
  static const Color primaryColor   = _defaultPrimary;
  static const Color secondaryColor = _defaultSecondary;

  // ── Tema estático (compatibilidade retroativa) ────────────
  /// Retorna o tema com as cores padrão do FitFlow.
  /// Prefira [buildTheme] ao criar novos clients white label.
  static ThemeData get darkTheme => buildTheme();

  // ── Tema dinâmico (white label) ───────────────────────────
  /// Constrói o [ThemeData] com cores customizáveis por cliente.
  ///
  /// Parâmetros opcionais: quando omitidos, usa a paleta padrão
  /// laranja do FitFlow, garantindo zero quebra no código atual.
  ///
  /// Exemplo:
  /// ```dart
  /// AppTheme.buildTheme(
  ///   primary:   ClientConfig.primaryColor,
  ///   secondary: ClientConfig.secondaryColor,
  /// )
  /// ```
  static ThemeData buildTheme({
    Color? primary,
    Color? secondary,
  }) {
    final p = primary   ?? _defaultPrimary;
    final s = secondary ?? _defaultSecondary;

    final baseTextTheme = ThemeData.dark().textTheme;

    return ThemeData(
      brightness: Brightness.dark,
      colorScheme: ColorScheme.dark(
        primary:   p,
        secondary: s,
        surface:   surfaceColor,
        onSurface: textPrimaryColor,
        onPrimary: Colors.black,
        outline:   borderColor,
      ),
      scaffoldBackgroundColor: backgroundColor,
      fontFamily: GoogleFonts.inter().fontFamily,
      textTheme: GoogleFonts.interTextTheme(baseTextTheme).copyWith(
        displayLarge:   GoogleFonts.montserrat(fontWeight: FontWeight.w900, color: textPrimaryColor),
        displayMedium:  GoogleFonts.montserrat(fontWeight: FontWeight.w900, color: textPrimaryColor),
        displaySmall:   GoogleFonts.montserrat(fontWeight: FontWeight.bold,  color: textPrimaryColor),
        headlineLarge:  GoogleFonts.montserrat(fontWeight: FontWeight.bold,  color: textPrimaryColor),
        headlineMedium: GoogleFonts.montserrat(fontWeight: FontWeight.bold,  color: textPrimaryColor),
        headlineSmall:  GoogleFonts.montserrat(fontWeight: FontWeight.bold,  color: textPrimaryColor),
        titleLarge:     GoogleFonts.montserrat(fontWeight: FontWeight.bold,  color: textPrimaryColor),
        titleMedium:    GoogleFonts.inter(fontWeight: FontWeight.w600, color: textPrimaryColor),
        titleSmall:     GoogleFonts.inter(fontWeight: FontWeight.w600, color: textPrimaryColor),
        bodyLarge:      GoogleFonts.inter(color: textPrimaryColor),
        bodyMedium:     GoogleFonts.inter(color: textSecondaryColor),
      ),
      useMaterial3: true,
      appBarTheme: AppBarTheme(
        backgroundColor: backgroundColor,
        elevation: 0,
        centerTitle: true,
        iconTheme: const IconThemeData(color: textPrimaryColor),
        titleTextStyle: GoogleFonts.montserrat(
          color: textPrimaryColor,
          fontSize: 18,
          fontWeight: FontWeight.bold,
          letterSpacing: 0.5,
        ),
      ),
      cardTheme: CardThemeData(
        color: surfaceColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: Color.fromRGBO(255, 255, 255, 0.08), width: 1),
        ),
        elevation: 0,
        shadowColor: Colors.transparent,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: p,
          foregroundColor: Colors.black,
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 24),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          textStyle: GoogleFonts.inter(fontWeight: FontWeight.bold, letterSpacing: 0.5),
          elevation: 0,
          shadowColor: Colors.transparent,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: false,
        fillColor: Colors.transparent,
        contentPadding: const EdgeInsets.symmetric(vertical: 18, horizontal: 16),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.15)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.2)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: p, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.redAccent.withValues(alpha: 0.5)),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Colors.redAccent, width: 1.5),
        ),
        labelStyle: GoogleFonts.inter(color: Colors.white54, fontSize: 13),
        prefixIconColor: Colors.white54,
        suffixIconColor: Colors.white54,
        hintStyle: GoogleFonts.inter(color: const Color(0xFF9CA3AF)),
      ),
    );
  }
}
