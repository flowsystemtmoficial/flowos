import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/convex_client.dart';

/// Preset color palette for products (avoids serializing raw ARGB values).
const List<Color> kProductColorPalette = [
  Colors.purpleAccent,
  Colors.orangeAccent,
  Color(0xFF00E5FF),
  Color(0xFF00F0FF),
  Colors.pinkAccent,
  Colors.greenAccent,
  Colors.amberAccent,
  Colors.redAccent,
  Colors.blueAccent,
  Colors.tealAccent,
];

/// Preset icon palette for products, keyed by a stable string id.
const Map<String, IconData> kProductIconPalette = {
  'apps': Icons.apps_outlined,
  'cut': Icons.content_cut,
  'fire': Icons.local_fire_department,
  'shield': Icons.shield,
  'fitness': Icons.fitness_center,
  'store': Icons.storefront,
  'restaurant': Icons.restaurant,
  'delivery': Icons.local_shipping,
  'spa': Icons.spa,
  'pets': Icons.pets,
  'medical': Icons.medical_services,
  'school': Icons.school,
};

/// Product status options and display metadata.
const Map<String, String> kProductStatusLabels = {
  'active': 'Ativo',
  'beta': 'Beta',
  'upcoming': 'Próximo',
  'inactive': 'Inativo',
};

Color productStatusColor(String? status) {
  switch (status) {
    case 'beta':
      return Colors.amberAccent;
    case 'upcoming':
      return Colors.blueAccent;
    case 'inactive':
      return Colors.white38;
    default:
      return Colors.greenAccent;
  }
}

String productStatusLabel(String? status) {
  return kProductStatusLabels[status] ?? kProductStatusLabels['active']!;
}

/// Loads/persists the FGA admin "products" catalog from the shared backend
/// (`fga_products` table, via `fga_products:list/create/update`) — so every
/// admin/device sees the same catalog, instead of per-device SharedPreferences.
class ProductsRepository {
  static Future<List<Map<String, dynamic>>> loadAll(WidgetRef ref) async {
    final client = ref.read(convexClientProvider);
    final response = await client.query('fga_products:list', {});
    final list = (response as List<dynamic>? ?? []);
    return list.map((e) => _decode(Map<String, dynamic>.from(e as Map))).toList();
  }

  /// Creates a new product entry; the backend generates a unique id from the name.
  static Future<Map<String, dynamic>> create(WidgetRef ref, Map<String, dynamic> product) async {
    final client = ref.read(convexClientProvider);
    final response = await client.mutation('fga_products:create', _encode(product));
    return _decode(Map<String, dynamic>.from(response as Map));
  }

  /// Persists an edit to an existing product (built-in or custom — both are
  /// just rows in `fga_products` now).
  static Future<void> update(WidgetRef ref, Map<String, dynamic> product) async {
    final client = ref.read(convexClientProvider);
    await client.mutation('fga_products:update', _encode(product));
  }

  static Future<void> delete(WidgetRef ref, String id) async {
    final client = ref.read(convexClientProvider);
    await client.mutation('fga_products:delete', {'id': id});
  }

  /// Converts UI-facing values (Color, IconData) into JSON-safe primitives
  /// before sending to the backend.
  static Map<String, dynamic> _encode(Map<String, dynamic> p) {
    final out = Map<String, dynamic>.from(p);
    final color = out['color'];
    if (color is Color) {
      final index = kProductColorPalette.indexOf(color);
      out['colorIndex'] = index >= 0 ? index : 0;
    }
    out.remove('color');
    final icon = out['icon'];
    if (icon is IconData) {
      final key = kProductIconPalette.entries.firstWhere(
        (e) => e.value == icon,
        orElse: () => kProductIconPalette.entries.first,
      ).key;
      out['iconKey'] = key;
    }
    out.remove('icon');
    out.remove('logoAsset');
    out.remove('coverPath');
    return out;
  }

  /// Converts the backend response (colorIndex/iconKey) back into UI-facing values.
  static Map<String, dynamic> _decode(Map<String, dynamic> p) {
    final out = Map<String, dynamic>.from(p);
    final colorIndex = out['colorIndex'];
    if (colorIndex is int) {
      out['color'] = kProductColorPalette[colorIndex.clamp(0, kProductColorPalette.length - 1)];
    } else {
      out['color'] = kProductColorPalette.first;
    }
    final iconKey = out['iconKey'];
    if (iconKey is String) {
      out['icon'] = kProductIconPalette[iconKey] ?? Icons.apps_outlined;
    } else {
      out['icon'] = Icons.apps_outlined;
    }
    return out;
  }
}
