import { api } from "@convex/_generated/api";
import { useAuth } from "@/hooks/use-auth";
import { useAdminShell } from "@/providers/AdminShellProvider";

export type OnboardingBannerHint = {
  showOnboardingBanner: boolean;
  progressFraction: number;
};

/** Assinatura compartilhada para banner mobile e sidebar do Layout. */
export function useOnboardingBannerHint(): OnboardingBannerHint | null | undefined {
  const { user } = useAuth();
  const adminShell = useAdminShell();

  if (user?.role !== "admin") return null;
  if (adminShell.isLoading) return undefined;
  return adminShell.shell?.onboardingHint ?? null;
}
