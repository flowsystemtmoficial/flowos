import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppTheme {
  static const primaryColor = Color(0xFFFF6D00); // Laranja Neon
  static const secondaryColor = Color(0xFFFF8C00); // Laranja Vibrante / Âmbar
  static const backgroundColor = Color(0xFF000000); // Preto Puro
  static const surfaceColor = Color(0xFF09090B); // Preto Profundo
  static const borderColor = Color(0xFF1F2937); // Bordas
  static const textPrimaryColor = Color(0xFFFFFFFF); // Branco Neve
  static const textSecondaryColor = Color(0xFF9CA3AF); // Cinza Prata

  static ThemeData get darkTheme {
    final baseTextTheme = ThemeData.dark().textTheme;
    
    return ThemeData(
      brightness: Brightness.dark,
      colorScheme: const ColorScheme.dark(
        primary: primaryColor,
        secondary: secondaryColor,
        surface: surfaceColor,
        onSurface: textPrimaryColor,
        onPrimary: Colors.black, // Texto em preto no botão Ciano
        outline: borderColor,
      ),
      scaffoldBackgroundColor: backgroundColor,
      fontFamily: GoogleFonts.inter().fontFamily,
      textTheme: GoogleFonts.interTextTheme(baseTextTheme).copyWith(
        displayLarge: GoogleFonts.montserrat(fontWeight: FontWeight.w900, color: textPrimaryColor),
        displayMedium: GoogleFonts.montserrat(fontWeight: FontWeight.w900, color: textPrimaryColor),
        displaySmall: GoogleFonts.montserrat(fontWeight: FontWeight.bold, color: textPrimaryColor),
        headlineLarge: GoogleFonts.montserrat(fontWeight: FontWeight.bold, color: textPrimaryColor),
        headlineMedium: GoogleFonts.montserrat(fontWeight: FontWeight.bold, color: textPrimaryColor),
        headlineSmall: GoogleFonts.montserrat(fontWeight: FontWeight.bold, color: textPrimaryColor),
        titleLarge: GoogleFonts.montserrat(fontWeight: FontWeight.bold, color: textPrimaryColor),
        titleMedium: GoogleFonts.inter(fontWeight: FontWeight.w600, color: textPrimaryColor),
        titleSmall: GoogleFonts.inter(fontWeight: FontWeight.w600, color: textPrimaryColor),
        bodyLarge: GoogleFonts.inter(color: textPrimaryColor),
        bodyMedium: GoogleFonts.inter(color: textSecondaryColor),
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
          backgroundColor: primaryColor,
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
          borderSide: const BorderSide(color: primaryColor, width: 1.5),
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
