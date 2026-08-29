import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../auth/auth_provider.dart';
import '../config/client_config.dart';

class OrgBrandColors {
  final Color primary;
  final Color secondary;
  final Color onPrimary;

  const OrgBrandColors({
    required this.primary,
    required this.secondary,
    required this.onPrimary,
  });

  static Color colorFromHex(String? hex, Color fallback) {
    if (hex == null || hex.trim().isEmpty) return fallback;
    var clean = hex.trim().replaceAll('#', '');
    if (clean.length == 3) {
      clean = clean.split('').map((char) => char + char).join();
    }
    if (clean.length != 6) return fallback;
    try {
      return Color(int.parse('FF$clean', radix: 16));
    } catch (_) {
      return fallback;
    }
  }

  static OrgBrandColors fromRef(WidgetRef ref) {
    final user = ref.read(authNotifierProvider).currentUser;
    final primary = colorFromHex(
      user?['ctPrimaryColor'] as String?,
      ClientConfig.primaryColor,
    );
    final secondary = colorFromHex(
      user?['ctSecondaryColor'] as String?,
      ClientConfig.secondaryColor,
    );
    final onPrimary = primary.computeLuminance() > 0.5 ? Colors.black : Colors.white;
    return OrgBrandColors(
      primary: primary,
      secondary: secondary,
      onPrimary: onPrimary,
    );
  }
}
