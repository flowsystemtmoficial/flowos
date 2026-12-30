import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/auth_provider.dart';
import '../../../core/auth/auth_service.dart';

/// Controle de acesso por perfil no GrillFlow.
///
/// O app é só do garçom: a gestão fica no painel web e o caixa no PDV Windows.
const grillPanelUrl = 'https://chefgrowth.fgaos.com.br/restaurante';
const grillHomeRoute = '/grillflow/mesas';
const grillUsePdvRoute = '/grillflow/usar-pdv';

final grillGarcomModeProvider = Provider<bool>((ref) {
  return ref.watch(currentUserProvider)?.role != 'grill_caixa';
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
  return role == 'grill_caixa' ? grillUsePdvRoute : grillHomeRoute;
}

bool isGrillAdminRole(String? role) {
  return role == 'grill_admin' || role == 'flowos_admin';
}

bool canAccessGrillRoute(String? role, String path) {
  if (role == null) return false;

  final normalized = path.split('?').first;
  if (normalized == '/change-password') return true;
  if (role == 'grill_caixa') return normalized == grillUsePdvRoute;

  return normalized.startsWith(grillHomeRoute) ||
      normalized == '/grillflow/sync-conflicts' ||
      normalized.startsWith('/settings/profile');
}

bool canAccessGrillModule(String? role, String route) =>
    canAccessGrillRoute(role, route);
