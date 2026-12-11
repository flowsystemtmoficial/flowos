export const PLATFORM_NAME = "AutoFlow";
export const MAIN_DOMAIN = "corretorlink.com.br";
export const LEGACY_MAIN_DOMAIN = "fightflowtm.com.br";
export const DEFAULT_APP_URL = `https://www.${MAIN_DOMAIN}`;
export const SUPPORT_EMAIL = "suporte@corretorlink.com.br";

export function getAppUrl(): string {
  return process.env.APP_URL ?? DEFAULT_APP_URL;
}
