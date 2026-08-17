import { useMemo } from "react";
import {
  ctDomainFromMobileOverride,
  extractCtDomainFromHostname,
  type CtDomainInfo,
} from "@/lib/ct-domain";
import { isNativeApp } from "@/lib/platform";
import { useAuth } from "@/hooks/use-auth";
import { useMobileCtContext } from "@/providers/MobileCtProvider";

export type ResolvedCtDomain = CtDomainInfo & {
  isLoading: boolean;
};

export function useCtDomain(): ResolvedCtDomain {
  const mobileCtx = useMobileCtContext();
  const { isLoading: authLoading } = useAuth();

  return useMemo((): ResolvedCtDomain => {
    if (isNativeApp() && mobileCtx) {
      if (mobileCtx.isLoading || authLoading) {
        return {
          subdomain: "",
          isCustom: false,
          hasCtContext: false,
          isLoading: true,
        };
      }

      // On native, saved Unidade is available for public portal flows (autoatendimento) without login.
      // CTLogin is web-only, so this does not affect login routing on the APK.
      if (mobileCtx.savedCt) {
        return {
          ...ctDomainFromMobileOverride(mobileCtx.savedCt.subdomain, mobileCtx.savedCt.isCustom),
          isLoading: false,
        };
      }

      return {
        subdomain: "",
        isCustom: false,
        hasCtContext: false,
        isLoading: false,
      };
    }

    return {
      ...extractCtDomainFromHostname(),
      isLoading: false,
    };
  }, [mobileCtx, authLoading]);
}

export function useCtDomainHostname(): string {
  const { subdomain, isCustom } = useCtDomain();
  if (isCustom) return subdomain;
  return subdomain;
}
