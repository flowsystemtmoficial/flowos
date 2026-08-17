import { useQuery } from "convex/react";
import { api } from "@convex/_generated/api";
import { useCtDomain } from "@/hooks/use-ct-domain";
import { isBrandedLauncherSubdomain } from "@/lib/native-launcher-branding";
import { isNativeApp } from "@/lib/platform";

/**
 * App shell sem sidebar desktop apenas no app nativo.
 * No browser, a sidebar lateral permanece no desktop; a barra inferior é só mobile.
 */
export function useAppShellLayout() {
  const nativeApp = isNativeApp();
  const { subdomain, isCustom, hasCtContext } = useCtDomain();

  const ctByDomain = useQuery(
    api.cts.getByDomain,
    hasCtContext ? { domain: subdomain, isCustom, minimal: true } : "skip",
  );

  const brandedAppShell =
    hasCtContext && (ctByDomain?.brandedLauncher === true || isBrandedLauncherSubdomain(subdomain));

  const hideDesktopSidebar = nativeApp;

  return {
    hideDesktopSidebar,
    brandedAppShell,
    ctByDomain,
  };
}
