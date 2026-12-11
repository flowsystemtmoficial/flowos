const instructorModules = [
  'members',
  'classes',
  'events',
  'profile',
  'notifications',
];

List<String>? adminModulesFromUser(Map<String, dynamic>? user) {
  final raw = user?['adminModules'];
  if (raw is List && raw.isNotEmpty) {
    return raw.map((e) => e.toString()).toList();
  }
  if (isInstructorUser(user)) {
    return List<String>.from(instructorModules);
  }
  return null;
}

bool isInstructorUser(Map<String, dynamic>? user) {
  if (user == null) return false;
  final role = user['role']?.toString().toLowerCase();
  return role == 'instructor' || role == 'instrutor' || role == 'professor';
}

bool hasRestrictedAdminAccess(Map<String, dynamic>? user) {
  final modules = adminModulesFromUser(user);
  return modules != null && modules.isNotEmpty;
}

bool canAccessAdminModule(Map<String, dynamic>? user, String moduleId) {
  if (user == null) return false;
  if (isStudentPortalUser(user)) return false;
  final role = user['role']?.toString().toLowerCase();
  if (role == 'admin' || role == 'owner') return true;

  if (moduleId == 'gestao') {
    return canAccessAdminModule(user, 'members') ||
        canAccessAdminModule(user, 'classes') ||
        canAccessAdminModule(user, 'events') ||
        canAccessAdminModule(user, 'store') ||
        canAccessAdminModule(user, 'sponsors') ||
        canAccessAdminModule(user, 'tutorials');
  }

  if (moduleId == 'operacao') {
    return canAccessAdminModule(user, 'whatsapp');
  }

  final modules = adminModulesFromUser(user);
  if (modules == null || modules.isEmpty) {
    return !isInstructorUser(user);
  }

  return modules.contains(moduleId) || modules.contains('*');
}

bool canWriteAdminModule(Map<String, dynamic>? user, String moduleId) {
  if (user == null) return false;
  final role = user['role']?.toString().toLowerCase();
  if (role == 'admin' || role == 'owner') return true;
  if (isInstructorUser(user) || hasRestrictedAdminAccess(user)) {
    return false;
  }
  return canAccessAdminModule(user, moduleId);
}

bool canViewMemberBilling(Map<String, dynamic>? user) {
  if (user == null) return false;
  final role = user['role']?.toString().toLowerCase();
  if (role == 'admin' || role == 'owner') return true;
  return !isInstructorUser(user) && !hasRestrictedAdminAccess(user);
}

bool canWriteEvents(Map<String, dynamic>? user) => canWriteAdminModule(user, 'events');

String? resolveAdminRouteModule(String location) {
  if (location.startsWith('/admin/operacao')) return 'operacao';
  if (location.startsWith('/admin/painel/gestao') || location.startsWith('/admin/gestao')) return 'gestao';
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
  return '/admin/painel';
}

String membersListRouteForUser(Map<String, dynamic>? user) {
  if (isInstructorUser(user)) {
    return '/admin/academia/membros/lista/aluno';
  }
  return '/admin/academia/membros/lista/todos';
}

String? redirectInstructorMembersRoute(
  Map<String, dynamic>? user,
  String location,
) {
  if (!isInstructorUser(user)) return null;

  const studentList = '/admin/academia/membros/lista/aluno';

  if (location.startsWith('/admin/academia/membros/formulario') ||
      location.startsWith('/admin/academia/membros/fatura')) {
    return '/admin/painel';
  }

  if (location == '/admin/academia/membros' ||
      location == '/admin/academia/membros/lista/todos' ||
      location == '/admin/academia/membros/lista/instrutor' ||
      location == '/admin/academia/membros/lista/admin') {
    return studentList;
  }

  return null;
}

String? redirectInstructorProfileRoute(
  Map<String, dynamic>? user,
  String location,
) {
  if (!isInstructorUser(user)) return null;
  if (!location.startsWith('/admin/perfil')) return null;

  const allowed = {
    '/admin/perfil',
    '/admin/perfil/configuracoes',
    '/admin/perfil/preferencias',
    '/admin/perfil/sobre',
    '/admin/perfil/faturas',
    '/admin/perfil/configuracoes/alterar-senha',
  };

  if (allowed.contains(location)) return null;

  if (location.startsWith('/admin/perfil/')) {
    return '/admin/perfil/configuracoes';
  }

  return null;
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
