import { createContext, useContext, type ReactNode } from "react";
import {
  useOnboardingBannerHint,
  type OnboardingBannerHint,
} from "@/hooks/use-onboarding-banner-hint";

const OnboardingHintContext = createContext<OnboardingBannerHint | null | undefined>(undefined);

export function OnboardingHintProvider({ children }: { children: ReactNode }) {
  const hint = useOnboardingBannerHint();
  return <OnboardingHintContext.Provider value={hint}>{children}</OnboardingHintContext.Provider>;
}

export function useOnboardingHintContext() {
  return useContext(OnboardingHintContext);
}
