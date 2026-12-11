import { useEffect } from "react";
import {
  buildPwaManifestHref,
  logoVersionFromStorage,
} from "../../lib/pwa-manifest";
import { useCt } from "@/hooks/use-ct-context";
import {
  applyCtPageMeta,
  resetManifestHref,
  upsertManifestHref,
} from "@/lib/ct-page-meta";

/** Aplica nome/logo da casa de leilão no manifest e meta tags do app admin. */
export function PwaBranding() {
  const { myCT } = useCt();

  useEffect(() => {
    if (myCT === undefined || myCT === null) {
      return;
    }

    const logoStorage = myCT.logo ?? myCT.logoUrl ?? null;
    const logoVersion = logoVersionFromStorage(logoStorage);
    const slug = myCT.subdomain ?? null;

    applyCtPageMeta({
      name: myCT.name,
      description: myCT.description,
      logoUrl: logoStorage,
      slug,
      logoVersion,
      primaryColor: myCT.primaryColor,
    });

    if (slug) {
      upsertManifestHref(buildPwaManifestHref(slug, logoVersion));
    }

    return () => {
      resetManifestHref();
    };
  }, [myCT]);

  return null;
}
