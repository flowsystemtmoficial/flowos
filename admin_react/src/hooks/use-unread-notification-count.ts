import { useQuery } from "convex/react";
import { api } from "@convex/_generated/api";
import { useAuth } from "@/hooks/use-auth";
import { useAdminShellOptional } from "@/providers/AdminShellProvider";

/** Badge de notificações — admin usa shell unificado; demais roles usam query dedicada. */
export function useUnreadNotificationCount(): number | undefined {
  const { token, user } = useAuth();
  const adminShell = useAdminShellOptional();

  const fallbackCount = useQuery(
    api.notifications.getUnreadCount,
    token && user?.role !== "admin" ? { token } : "skip",
  );

  if (user?.role === "admin" && adminShell) {
    if (adminShell.isLoading) return undefined;
    return adminShell.shell?.unreadCount ?? 0;
  }

  return fallbackCount;
}
