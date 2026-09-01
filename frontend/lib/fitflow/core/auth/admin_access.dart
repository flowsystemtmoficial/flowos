List<String>? adminModulesFromUser(Map<String, dynamic>? user) {
  final raw = user?['adminModules'];
  if (raw == null) return null;
  if (raw is List) return raw.map((e) => e.toString()).toList();
  return null;
}

bool hasRestrictedAdminAccess(Map<String, dynamic>? user) {
  final modules = adminModulesFromUser(user);
  return modules != null && modules.isNotEmpty;
}

bool canAccessAdminModule(Map<String, dynamic>? user, String moduleId) {
  if (user == null) return false;
  final role = user['role']?.toString().toLowerCase();
  if (role == 'admin' || role == 'owner') return true;

  final modules = adminModulesFromUser(user);
  if (modules == null || modules.isEmpty) {
    return role != 'instructor';
  }

  return modules.contains(moduleId) || modules.contains('*');
}

String? resolveAdminRouteModule(String location) {
  if (location.startsWith('/admin/academia/eventos')) return 'events';
  if (location.startsWith('/admin/academia/membros')) return 'members';
  if (location.startsWith('/admin/academia/turmas')) return 'classes';
  if (location.startsWith('/admin/academia/planos')) return 'finance';
  if (location.startsWith('/admin/academia/loja')) return 'store';
  if (location.startsWith('/admin/academia/automacao')) return 'whatsapp';
  if (location.startsWith('/admin/academia/tutoriais')) return 'tutorials';
  if (location.startsWith('/admin/academia/site')) return 'site';
  if (location.startsWith('/admin/academia/patrocinadores')) return 'sponsors';
  if (location.startsWith('/admin/financeiro')) return 'finance';
  if (location.startsWith('/admin/painel/metricas')) return 'metrics';
  if (location.startsWith('/admin/painel/compartilhar')) return 'share';
  if (location.startsWith('/admin/painel/notificacoes')) return 'notifications';
  if (location.startsWith('/admin/perfil')) return 'profile';
  return null;
}

String defaultAdminHomeForUser(Map<String, dynamic>? user) {
  if (hasRestrictedAdminAccess(user)) {
    return '/admin/academia/eventos';
  }
  return '/admin/painel';
}

bool isStudentPortalUser(Map<String, dynamic>? user, {bool viewingAsStudent = false}) {
  if (viewingAsStudent) return true;
  final role = user?['role']?.toString().toLowerCase();
  return role == 'student' || role == 'member' || role == 'aluno';
}

String? resolveAuthenticatedHome(
  Map<String, dynamic>? user, {
  bool viewingAsStudent = false,
}) {
  if (user == null) return null;
  if (isStudentPortalUser(user, viewingAsStudent: viewingAsStudent)) {
    return '/aluno/painel';
  }
  return defaultAdminHomeForUser(user);
}

bool isBootstrapRoute(String location) {
  final normalized = location.split('?').first;
  return normalized == '/' ||
      normalized == '/login' ||
      normalized == '/cadastro' ||
      normalized == '/index.html' ||
      normalized.endsWith('/index.html');
}

String? normalizeRouterPath(String location) {
  final normalized = location.split('?').first;
  if (normalized == '/index.html' || normalized.endsWith('/index.html')) {
    return '/';
  }
  return null;
}
