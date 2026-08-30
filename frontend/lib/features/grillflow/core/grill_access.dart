/// Controle de acesso por perfil no GrillFlow.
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
  return true;
}
