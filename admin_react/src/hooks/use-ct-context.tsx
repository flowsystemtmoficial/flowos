import { createContext, useContext, useMemo } from "react";
import { useQuery } from "convex/react";
import type { FunctionReturnType } from "convex/server";
import { api } from "@convex/_generated/api";
import { useAdminShell } from "@/providers/AdminShellProvider";
import { useAuth } from "@/hooks/use-auth";

export type MyCT = NonNullable<FunctionReturnType<typeof api.cts.getMyCT>>;

export type CtBetaFlags = {
  eventsEnabled: boolean;
  storeEnabled: boolean;
  siteEnabled: boolean;
  sponsorsEnabled: boolean;
  facialAttendanceEnabled: boolean;
  couponsEnabled: boolean;
};

type CtContextValue = {
  myCT: MyCT | null | undefined;
  betaFlags: CtBetaFlags | null;
  isLoading: boolean;
};

const CtContext = createContext<CtContextValue | undefined>(undefined);

export function CtProvider({ children }: { children: React.ReactNode }) {
  const { token, user } = useAuth();
  const adminShell = useAdminShell();
  const isAdmin = user?.role === "admin";

  // For admin users, use AdminShell data
  const adminMyCT = adminShell.shell?.unidade;

  // For non-admin users, fetch via getMyCT
  const nonAdminMyCT = useQuery(api.cts.getMyCT, token && !isAdmin ? { token } : "skip");

  const myCT = isAdmin ? adminMyCT : nonAdminMyCT;
  const isLoading = isAdmin ? adminShell.isLoading : nonAdminMyCT === undefined;

  const betaFlags = useMemo((): CtBetaFlags | null => {
    if (!myCT) return null;
    return {
      eventsEnabled: myCT.eventsEnabled !== false,
      storeEnabled: !!myCT.storeEnabled,
      siteEnabled: !!myCT.siteEnabled,
      sponsorsEnabled: myCT.sponsorsEnabled !== false,
      facialAttendanceEnabled: !!myCT.facialAttendanceEnabled,
      couponsEnabled: myCT.couponsEnabled !== false,
    };
  }, [myCT]);

  return (
    <CtContext.Provider
      value={{
        myCT: myCT ?? null,
        betaFlags,
        isLoading,
      }}
    >
      {children}
    </CtContext.Provider>
  );
}

export function useCt() {
  const context = useContext(CtContext);
  if (context === undefined) {
    throw new Error("useCt deve ser usado dentro de CtProvider");
  }
  return context;
}
