import { useMemo } from "react";

/** Data ISO estável (YYYY-MM-DD) para queries Convex — evita re-render em loop. */
export function useTodayIso(): string {
  return useMemo(() => new Date().toISOString().slice(0, 10), []);
}

/** Mês atual estável (YYYY-MM) para queries Convex. */
export function useCurrentMonthIso(): string {
  return useMemo(() => new Date().toISOString().slice(0, 7), []);
}
