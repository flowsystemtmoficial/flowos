export function isGoogleLoginEnabled(): boolean {
  const enabled = import.meta.env.VITE_GOOGLE_LOGIN_ENABLED === "true";
  const clientId = import.meta.env.VITE_GOOGLE_CLIENT_ID?.trim();
  return enabled && !!clientId;
}
