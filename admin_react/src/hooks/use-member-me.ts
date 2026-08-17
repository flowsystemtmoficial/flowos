import { useQuery } from "convex/react";
import { api } from "@convex/_generated/api";

/** Dados do usuário autenticado + membro vinculado (qualquer papel). */
export function useMemberMe(token: string | null) {
  const data = useQuery(api.members.getMe, token ? { token } : "skip");
  if (data === undefined) return undefined;
  if (!data?.member) return null;
  return data.member;
}
