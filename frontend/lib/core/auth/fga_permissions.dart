import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

class FgaUserPermissions {
  final String email;
  final List<String> allowedProductIds; // 'barberflow', 'grillflow', 'guardian'
  final bool hasVpsMonitor;
  final bool hasMarketing;
  final bool hasPlanning;
  final bool hasFullAdmin;

  const FgaUserPermissions({
    required this.email,
    required this.allowedProductIds,
    this.hasVpsMonitor = false,
    this.hasMarketing = false,
    this.hasPlanning = true,
    this.hasFullAdmin = false,
  });

  factory FgaUserPermissions.fromJson(Map<String, dynamic> json) {
    return FgaUserPermissions(
      email: json['email'] ?? '',
      allowedProductIds: List<String>.from(json['allowedProductIds'] ?? []),
      hasVpsMonitor: json['hasVpsMonitor'] ?? false,
      hasMarketing: json['hasMarketing'] ?? false,
      hasPlanning: json['hasPlanning'] ?? true,
      hasFullAdmin: json['hasFullAdmin'] ?? false,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'email': email,
      'allowedProductIds': allowedProductIds,
      'hasVpsMonitor': hasVpsMonitor,
      'hasMarketing': hasMarketing,
      'hasPlanning': hasPlanning,
      'hasFullAdmin': hasFullAdmin,
    };
  }
}

class FgaPermissionsManager {
  static final Map<String, FgaUserPermissions> _customPermissions = {};

  static void clear() {
    _customPermissions.clear();
  }

  static void setPermissions(String email, FgaUserPermissions permissions) {
    _customPermissions[email.toLowerCase().trim()] = permissions;
  }

  static void setAllPermissions(List<FgaUserPermissions> permissionsList) {
    _customPermissions.clear();
    for (var perm in permissionsList) {
      _customPermissions[perm.email.toLowerCase().trim()] = perm;
    }
  }

  static Future<void> loadFromPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString('fga_cached_permissions');
      if (saved != null) {
        final List<dynamic> decoded = jsonDecode(saved);
        _customPermissions.clear();
        for (var item in decoded) {
          final perm = FgaUserPermissions.fromJson(item as Map<String, dynamic>);
          _customPermissions[perm.email.toLowerCase().trim()] = perm;
        }
      }
    } catch (_) {}
  }

  static Future<void> saveToPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = _customPermissions.values.map((p) => p.toJson()).toList();
      await prefs.setString('fga_cached_permissions', jsonEncode(list));
    } catch (_) {}
  }
}

FgaUserPermissions getPermissions(String? email) {
  if (email == null) {
    return const FgaUserPermissions(
      email: '',
      allowedProductIds: [],
      hasPlanning: false,
    );
  }

  final normalized = email.toLowerCase().trim();

  // Se houver permissão customizada cadastrada dinamicamente, usa ela
  if (FgaPermissionsManager._customPermissions.containsKey(normalized)) {
    return FgaPermissionsManager._customPermissions[normalized]!;
  }

  // 1. Gabriel (Administrador Geral - Acesso Total)
  if (normalized == 'gabriel@flowos.com' ||
      normalized == 'suporte@flowos.com' ||
      normalized == 'admin@flowos.com' ||
      normalized.contains('gabriel')) {
    return const FgaUserPermissions(
      email: 'gabriel@flowos.com',
      allowedProductIds: ['barberflow', 'grillflow', 'guardian', 'fitflow', 'autoflow', 'open', 'flowos', 'sites'],
      hasVpsMonitor: true,
      hasMarketing: true,
      hasPlanning: true,
      hasFullAdmin: true,
    );
  }

  // 2. Assis (Restrito a Sentinela GPS / guardian)
  if (normalized == 'franciscoassis@gmail.com' ||
      normalized == 'franciscoalmeida082008@gmail.com' ||
      normalized == 'assis@flowos.com') {
    return const FgaUserPermissions(
      email: 'franciscoalmeida082008@gmail.com',
      allowedProductIds: ['guardian'],
      hasVpsMonitor: false,
      hasMarketing: false,
      hasPlanning: true,
      hasFullAdmin: false,
    );
  }

  // 3. Douglas (Restrito a Agenda OS / barberflow)
  if (normalized == 'douglas@flowos.com') {
    return const FgaUserPermissions(
      email: 'douglas@flowos.com',
      allowedProductIds: ['barberflow'],
      hasVpsMonitor: false,
      hasMarketing: false,
      hasPlanning: true,
      hasFullAdmin: false,
    );
  }

  // Fallback padrão: Acesso Total para desenvolvedores/administradores não mapeados
  return const FgaUserPermissions(
    email: '',
    allowedProductIds: ['barberflow', 'grillflow', 'guardian', 'fitflow', 'autoflow', 'open', 'flowos', 'sites'],
    hasVpsMonitor: true,
    hasMarketing: true,
    hasPlanning: true,
    hasFullAdmin: true,
  );
}
