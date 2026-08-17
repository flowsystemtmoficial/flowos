export const ADMIN_ONLY_ROUTES = [
  "/membros",
  "/financeiro",
  "/gestao-presenca",
  "/academia",
  "/configuracoes/dominio",
  "/marketing",
  "/onboarding",
  "/eventos",
  "/loja",
] as const;

export const STUDENT_ONLY_ROUTES = ["/minhas-turmas", "/meus-eventos", "/minha-loja"] as const;

export const SHARED_BILLING_ROUTES = ["/mensalidades"] as const;

export const INSTRUCTOR_ONLY_ROUTES = ["/minhas-turmas-instrutor"] as const;

export function isRouteMatch(route: string, path: string) {
  return path === route || path.startsWith(`${route}/`);
}

export function isAdminOnlyRoute(path: string) {
  // /eventos/:id is accessible to all roles
  if (path.startsWith("/eventos/") && path !== "/eventos" && path !== "/eventos/") {
    return false;
  }

  return ADMIN_ONLY_ROUTES.some((route) => isRouteMatch(route, path));
}

export function isStudentOnlyRoute(path: string) {
  return STUDENT_ONLY_ROUTES.some((route) => isRouteMatch(route, path));
}

export function isInstructorOnlyRoute(path: string) {
  return INSTRUCTOR_ONLY_ROUTES.some((route) => isRouteMatch(route, path));
}

export function isSharedBillingRoute(path: string) {
  return SHARED_BILLING_ROUTES.some((route) => isRouteMatch(route, path));
}
