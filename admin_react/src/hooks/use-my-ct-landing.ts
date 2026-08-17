import { useMemo } from "react";
import { useQuery } from "convex/react";
import type { FunctionReturnType } from "convex/server";
import { api } from "@convex/_generated/api";
import { useAuth } from "@/hooks/use-auth";
import { useCt, type MyCT } from "@/hooks/use-ct-context";

type LandingPayload = NonNullable<FunctionReturnType<typeof api.cts.getMyCTLandingPage>>;

export type MyCTWithLanding = MyCT & Partial<LandingPayload>;

/** Landing page + sponsors — use em editor, perfil, modalidades e onboarding. */
export function useMyCTLandingPage(enabled = true) {
  const { token, user } = useAuth();
  return useQuery(
    api.cts.getMyCTLandingPage,
    enabled && token && user?.role === "admin" ? { token } : "skip",
  );
}

/** True enquanto getMyCTLandingPage ainda não retornou (admin com landing habilitada). */
export function useMyCTLandingLoading(enabled = true): boolean {
  const { myCT } = useCt();
  const landing = useMyCTLandingPage(enabled);
  return enabled && myCT !== undefined && myCT !== null && landing === undefined;
}

/** Resumo do Unidade + landing (quando a query de landing terminar de carregar). */
export function useMyCTWithLanding(enabled = true): MyCTWithLanding | null | undefined {
  const { myCT } = useCt();
  const landing = useMyCTLandingPage(enabled);

  return useMemo(() => {
    if (myCT === undefined) return undefined;
    if (myCT === null) return null;
    if (enabled && landing === undefined) return undefined;
    if (landing === null || !enabled) return { ...myCT };
    return { ...myCT, ...landing };
  }, [myCT, landing, enabled]);
}
