import React, { createContext, useContext } from "react";
import { useQuery } from "convex/react";
import type { FunctionReturnType } from "convex/server";
import { api } from "@convex/_generated/api";
import { useAuth } from "@/hooks/use-auth";

export type MyCT = NonNullable<FunctionReturnType<typeof api.cts.getMyCT>>;

type CtContextValue = {
  myCT: MyCT | null | undefined;
  isLoading: boolean;
};

const CtContext = createContext<CtContextValue | undefined>(undefined);

export function CtProvider({ children }: { children: React.ReactNode }) {
  const { token, user } = useAuth();
  const myCT = useQuery(
    api.cts.getMyCT,
    token && user?.role === "admin" ? { token } : "skip",
  );

  return (
    <CtContext.Provider
      value={{
        myCT: myCT ?? null,
        isLoading: myCT === undefined && !!token && user?.role === "admin",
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
