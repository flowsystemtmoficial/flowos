import React, { createContext, useContext, useEffect } from "react";
import { useQuery } from "convex/react";
import type { FunctionReturnType } from "convex/server";
import { api } from "@convex/_generated/api";
import { useAuth } from "@/hooks/use-auth";
import { isNativeApp } from "@/lib/platform";
import { saveOfflineCache } from "@/lib/mobile-offline-cache";
import { useHydratedOfflineCache } from "@/hooks/use-mobile-offline-cache";

export type AdminShellContext = NonNullable<
  FunctionReturnType<typeof api.shell.getAdminShellContext>
>;

type AdminShellContextValue = {
  shell: AdminShellContext | null | undefined;
  isLoading: boolean;
};

const AdminShellContext = createContext<AdminShellContextValue | undefined>(undefined);

export function AdminShellProvider({ children }: { children: React.ReactNode }) {
  const { token, user } = useAuth();
  const isAdmin = user?.role === "admin";
  const cachedShell = useHydratedOfflineCache<AdminShellContext>("admin_shell");

  const shell = useQuery(api.shell.getAdminShellContext, token && isAdmin ? { token } : "skip");

  useEffect(() => {
    if (!isNativeApp() || !isAdmin || shell === undefined || shell === null) return;
    void saveOfflineCache("admin_shell", shell);
  }, [isAdmin, shell]);

  const resolvedShell =
    shell !== undefined ? shell : cachedShell.isHydrating ? undefined : cachedShell.data;

  return (
    <AdminShellContext.Provider
      value={{
        shell: resolvedShell ?? null,
        isLoading:
          (shell === undefined && cachedShell.isHydrating) ||
          (shell === undefined && !!token && isAdmin && !cachedShell.data),
      }}
    >
      {children}
    </AdminShellContext.Provider>
  );
}

export function useAdminShell() {
  const context = useContext(AdminShellContext);
  if (context === undefined) {
    throw new Error("useAdminShell deve ser usado dentro de AdminShellProvider");
  }
  return context;
}

export function useAdminShellOptional() {
  return useContext(AdminShellContext);
}
