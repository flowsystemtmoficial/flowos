import 'package:flutter/material.dart';

class ClientConfig {
  ClientConfig._();

  static const String orgSlug = String.fromEnvironment(
    'ORG_SLUG',
    defaultValue: 'grillflow',
  );

  static const String appName = String.fromEnvironment(
    'APP_NAME',
    defaultValue: 'GrillFlow',
  );

  static const String primaryColorHex = String.fromEnvironment(
    'PRIMARY_COLOR',
    defaultValue: 'FF4500',
  );

  static const String secondaryColorHex = String.fromEnvironment(
    'SECONDARY_COLOR',
    defaultValue: 'FFB300',
  );

  static const String logoUrl = String.fromEnvironment(
    'LOGO_URL',
    defaultValue: '',
  );

  static const String serverUrl = String.fromEnvironment(
    'SERVER_URL',
    defaultValue: 'https://api.fgaos.com.br',
  );

  static Color get primaryColor {
    try {
      return Color(int.parse('0xFF$primaryColorHex'));
    } catch (_) {
      return const Color(0xFFFF4500);
    }
  }

  static Color get secondaryColor {
    try {
      return Color(int.parse('0xFF$secondaryColorHex'));
    } catch (_) {
      return const Color(0xFFFFB300);
    }
  }

  static bool get isCustomClient => orgSlug != 'grillflow';
}
