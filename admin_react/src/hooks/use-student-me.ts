import { useMemberMe } from "@/hooks/use-member-me";

/** @deprecated Use `useMemberMe` */
export function useStudentMe(token: string | null) {
  return useMemberMe(token);
}
