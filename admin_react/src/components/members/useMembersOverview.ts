import { useMemo } from "react";
import { useQuery } from "convex/react";
import { api } from "@convex/_generated/api";

export function useMembersOverview(token: string | null) {
  const overview = useQuery(api.members.getOverviewCounts, token ? { token } : "skip");

  return useMemo(
    () => ({
      isLoading: overview === undefined,
      alunos: {
        total: overview?.students.total ?? 0,
        pendingCash: 0,
        late: overview?.students.late ?? 0,
      },
      instrutores: {
        active: overview?.instructors.active ?? 0,
        pending: overview?.instructors.pending ?? 0,
      },
      admins: {
        total: overview?.admins.total ?? 0,
        pendingInvites: overview?.admins.pendingInvites ?? 0,
      },
      total: overview?.total ?? 0,
    }),
    [overview],
  );
}
