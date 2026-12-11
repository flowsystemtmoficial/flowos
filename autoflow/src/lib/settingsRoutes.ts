export const SETTINGS_SECTIONS = [
  "perfil",
  "admin",
  "seguranca",
  "integracoes",
] as const;

export type SettingsSection = (typeof SETTINGS_SECTIONS)[number];

export const settingsRoutes = {
  base: "/configuracoes",
  perfil: "/configuracoes/perfil",
  admin: "/configuracoes/admin",
  seguranca: "/configuracoes/seguranca",
  integracoes: "/configuracoes/integracoes",
  infinityPay: "/configuracoes/integracoes/infinitypay",
} as const;

export const ADMIN_SETTINGS_SECTIONS: SettingsSection[] = ["admin", "integracoes"];

export function isSettingsSection(value: string): value is SettingsSection {
  return (SETTINGS_SECTIONS as readonly string[]).includes(value);
}
