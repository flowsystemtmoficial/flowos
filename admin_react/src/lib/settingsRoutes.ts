export const SETTINGS_ROUTES = {
  base: "/configuracoes",
  perfil: "/configuracoes/perfil",
  seguranca: "/configuracoes/seguranca",
  notificacoes: "/configuracoes/notificacoes",
  dominio: "/configuracoes/dominio",
  adminsInMembros: "/membros?papel=admin",
} as const;

export type SettingsTab = "perfil" | "seguranca" | "notificacoes" | "dominio";

export function getSettingsTabFromPath(path: string): SettingsTab {
  const base = path.split("?")[0] ?? path;
  if (base.startsWith(SETTINGS_ROUTES.seguranca)) return "seguranca";
  if (base.startsWith(SETTINGS_ROUTES.notificacoes)) return "notificacoes";
  if (base.startsWith(SETTINGS_ROUTES.dominio)) return "dominio";
  return "perfil";
}

export function isSettingsPath(path: string): boolean {
  const base = path.split("?")[0] ?? path;
  return base === SETTINGS_ROUTES.base || base.startsWith(`${SETTINGS_ROUTES.base}/`);
}
