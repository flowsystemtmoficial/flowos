export const NOTIFICATION_ROUTES = {
  inbox: "/notificacoes",
} as const;

export function isNotificationsInboxPath(path: string): boolean {
  const pathname = path.split("?")[0]?.split("#")[0] ?? path;
  return pathname === NOTIFICATION_ROUTES.inbox;
}
