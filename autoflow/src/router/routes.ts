export const ADMIN_ONLY_ROUTES = [
  "/veiculos",
  "/clientes",
  "/financeiro",
  "/administracao",
  "/integracoes",
  "/configuracoes/admin",
  "/configuracoes/integracoes",
] as const;

export function isRouteMatch(route: string, path: string) {
  return path === route || path.startsWith(`${route}/`);
}

export function isAdminOnlyRoute(path: string) {
  return ADMIN_ONLY_ROUTES.some((route) => isRouteMatch(route, path));
}
