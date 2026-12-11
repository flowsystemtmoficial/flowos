import 'package:flutter/material.dart';

class ConectaColors {
  ConectaColors._();

  static const Color background = Color(0xFF060913);
  static const Color surface = Color(0xFF0D1324);
  static const Color surfaceElevated = Color(0xFF141D35);
  static const Color surfaceBorder = Color(0xFF222E4D);

  static const Color primaryBlue = Color(0xFF2F80FF);
  static const Color accentCyan = Color(0xFF38BDF8);
  static const Color primaryPurple = Color(0xFF7C3AED);
  static const Color accentPurple = Color(0xFFA855F7);

  static const Color textPrimary = Color(0xFFF8FAFC);
  static const Color textSecondary = Color(0xFF94A3B8);
  static const Color textMuted = Color(0xFF64748B);

  static const Color success = Color(0xFF10B981);
  static const Color warning = Color(0xFFF59E0B);
  static const Color error = Color(0xFFEF4444);

  static const LinearGradient brandGradient = LinearGradient(
    colors: [primaryBlue, primaryPurple],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}

class ConectaTheme {
  ConectaTheme._();

  static ThemeData get darkTheme {
    final base = ThemeData.dark(useMaterial3: true);
    const colorScheme = ColorScheme.dark(
      primary: ConectaColors.primaryBlue,
      secondary: ConectaColors.primaryPurple,
      tertiary: ConectaColors.accentCyan,
      surface: ConectaColors.surface,
      error: ConectaColors.error,
      onPrimary: Colors.white,
      onSecondary: Colors.white,
      onSurface: ConectaColors.textPrimary,
    );

    return base.copyWith(
      colorScheme: colorScheme,
      scaffoldBackgroundColor: ConectaColors.background,
      canvasColor: ConectaColors.background,
      appBarTheme: const AppBarTheme(
        backgroundColor: ConectaColors.background,
        foregroundColor: ConectaColors.textPrimary,
        elevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: ConectaColors.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: ConectaColors.surfaceBorder),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: ConectaColors.surfaceElevated,
        hintStyle: const TextStyle(color: ConectaColors.textMuted),
        labelStyle: const TextStyle(color: ConectaColors.textSecondary),
        prefixIconColor: ConectaColors.textSecondary,
        suffixIconColor: ConectaColors.textSecondary,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: ConectaColors.surfaceBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: ConectaColors.surfaceBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(
            color: ConectaColors.primaryBlue,
            width: 1.6,
          ),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: ConectaColors.error),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: ConectaColors.primaryBlue,
          foregroundColor: Colors.white,
          minimumSize: const Size(0, 50),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: ConectaColors.textPrimary,
          side: const BorderSide(color: ConectaColors.surfaceBorder),
          minimumSize: const Size(0, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: ConectaColors.surfaceElevated,
        selectedColor: ConectaColors.primaryPurple.withValues(alpha: 0.25),
        labelStyle: const TextStyle(color: ConectaColors.textPrimary),
        side: const BorderSide(color: ConectaColors.surfaceBorder),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: ConectaColors.surface,
        indicatorColor: ConectaColors.primaryBlue.withValues(alpha: 0.22),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 11,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected
                ? ConectaColors.textPrimary
                : ConectaColors.textSecondary,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected
                ? ConectaColors.accentCyan
                : ConectaColors.textSecondary,
          );
        }),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: ConectaColors.surfaceElevated,
        contentTextStyle: const TextStyle(color: ConectaColors.textPrimary),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}
