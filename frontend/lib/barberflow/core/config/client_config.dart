import 'package:flutter/material.dart';

class ClientConfig {
  ClientConfig._();

  static const String orgSlug = String.fromEnvironment(
    'ORG_SLUG',
    defaultValue: 'barberflow',
  );

  static const String appName = String.fromEnvironment(
    'APP_NAME',
    defaultValue: 'Agenda OS',
  );

  static const String primaryColorHex = String.fromEnvironment(
    'PRIMARY_COLOR',
    defaultValue: '00F0FF',
  );

  static const String secondaryColorHex = String.fromEnvironment(
    'SECONDARY_COLOR',
    defaultValue: '0B0C10',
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
      return const Color(0xFF00F0FF);
    }
  }

  static Color get secondaryColor {
    try {
      return Color(int.parse('0xFF$secondaryColorHex'));
    } catch (_) {
      return const Color(0xFF0B0C10);
    }
  }

  static bool get isCustomClient => orgSlug != 'barberflow';
}
