import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/auth_provider.dart';
import '../../../core/auth/auth_service.dart';

/// Controle de acesso por perfil no GrillFlow.
final grillGarcomModeProvider = Provider<bool>((ref) {
  return ref.watch(currentUserProvider)?.role == 'grill_garcom';
});

String formatGrillWaiterName(String? username, {String? email}) {
  if (username != null && username.trim().isNotEmpty) {
    return username
        .trim()
        .replaceAll('.', ' ')
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .map((part) => part[0].toUpperCase() + part.substring(1).toLowerCase())
        .join(' ');
  }
  if (email != null && email.contains('@')) {
    return formatGrillWaiterName(email.split('@').first);
  }
  return 'Garçom';
}

String grillWaiterDisplayName(WidgetRef ref) {
  final user = ref.read(currentUserProvider);
  final ctx = ref.read(userContextProvider).valueOrNull;
  final username = ctx?['user']?['username'] as String? ?? user?.username;
  return formatGrillWaiterName(username, email: user?.email);
}

String grillHomeRouteForRole(String? role) {
  switch (role) {
    case 'grill_garcom':
      return '/grillflow/mesas';
    case 'grill_caixa':
      return '/grillflow/caixa';
    default:
      return '/grillflow/command-center';
  }
}

bool isGrillAdminRole(String? role) {
  return role == 'grill_admin' || role == 'flowos_admin';
}

bool canAccessGrillRoute(String? role, String path) {
  if (role == null) return false;
  if (isGrillAdminRole(role)) return true;

  final normalized = path.split('?').first;

  switch (role) {
    case 'grill_garcom':
      return normalized.startsWith('/grillflow/mesas') ||
          normalized.startsWith('/settings/profile') ||
          normalized == '/change-password';
    case 'grill_caixa':
      return normalized.startsWith('/grillflow/caixa') ||
          normalized.startsWith('/grillflow/balcao') ||
          normalized.startsWith('/grillflow/comanda-rapida') ||
          normalized.startsWith('/grillflow/mesas') ||
          normalized.startsWith('/settings/profile') ||
          normalized == '/change-password';
    default:
      return true;
  }
}

bool canAccessGrillModule(String? role, String route) {
  if (isGrillAdminRole(role)) return true;
  if (role == 'grill_garcom') {
    return route.startsWith('/grillflow/mesas');
  }
  if (role == 'grill_caixa') {
    return route.startsWith('/grillflow/caixa') ||
        route.startsWith('/grillflow/balcao') ||
        route.startsWith('/grillflow/mesas');
  }
  return true;
}
