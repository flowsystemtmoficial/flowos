import { useMemberMe } from "@/hooks/use-member-me";

/** @deprecated Use `useMemberMe` */
export function useInstructorMe(token: string | null) {
  return useMemberMe(token);
}
