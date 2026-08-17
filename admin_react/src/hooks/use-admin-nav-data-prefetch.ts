import { useCallback, useState } from "react";
import { usePaginatedQuery, useQuery } from "convex/react";
import { api } from "@convex/_generated/api";
import { useAuth } from "@/hooks/use-auth";
import { prefetchRouteForHref } from "@/lib/routePrefetch";

type PrefetchModule = "membros" | "academia";

/**
 * Pré-assina queries Convex ao interagir com a bottom nav (além do prefetch de chunks JS).
 * Montar uma vez no shell autenticado (ex.: MobileBottomNav).
 */
export function useAdminNavDataPrefetch() {
  const { token, user } = useAuth();
  const [prefetchModules, setPrefetchModules] = useState<Set<PrefetchModule>>(() => new Set());

  const isAdmin = user?.role === "admin";

  const prefetchMembros = prefetchModules.has("membros");
  const prefetchAcademia = prefetchModules.has("academia");

  usePaginatedQuery(
    api.members.listByCTPaginated,
    token && isAdmin && prefetchMembros ? { token } : "skip",
    { initialNumItems: 30 },
  );

  useQuery(api.members.getOverviewCounts, token && isAdmin && prefetchMembros ? { token } : "skip");

  useQuery(
    api.categories.getCategoryStats,
    token && isAdmin && prefetchAcademia ? { token } : "skip",
  );

  const prefetchRoute = useCallback(
    (href: string) => {
      prefetchRouteForHref(href);

      if (!token || !isAdmin) return;

      const path = href.split("?")[0] ?? href;
      if (path.startsWith("/membros")) {
        setPrefetchModules((prev) => new Set(prev).add("membros"));
      }
      if (path.startsWith("/academia")) {
        setPrefetchModules((prev) => new Set(prev).add("academia"));
      }
    },
    [isAdmin, token],
  );

  return { prefetchRoute };
}
