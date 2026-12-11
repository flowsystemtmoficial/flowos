import { useEffect } from "react";
import { useQuery } from "convex/react";
import { useLocation } from "wouter";
import { api } from "@convex/_generated/api";
import {
  buildPwaManifestHref,
  logoVersionFromStorage,
} from "../../lib/pwa-manifest";
import { applyCtPageMeta, resetPageMeta, upsertManifestHref } from "@/lib/ct-page-meta";
import { parseTenantRoute } from "@/lib/urls";

/** Atualiza title e Open Graph com dados do CT (WhatsApp, Telegram, etc.). */
export function CtPageMeta() {
  const [location] = useLocation();
  const pathWithoutQuery = location.split("?")[0] ?? location;
  const tenantRoute = parseTenantRoute(pathWithoutQuery);
  const slug = tenantRoute?.slug;

  const ct = useQuery(
    api.cts.getBySlug,
    slug ? { slug, minimal: true } : "skip",
  );

  useEffect(() => {
    if (!slug) {
      resetPageMeta();
      return;
    }

    if (ct === undefined) return;

    if (ct === null) {
      resetPageMeta();
      return;
    }

    const logoVersion = logoVersionFromStorage(ct.logo);

    applyCtPageMeta({
      name: ct.name,
      description: ct.description,
      logoUrl: ct.logo,
      slug,
      logoVersion,
      primaryColor: ct.primaryColor,
    });
    upsertManifestHref(buildPwaManifestHref(slug, logoVersion));

    return () => {
      resetPageMeta();
    };
  }, [slug, ct]);

  useEffect(() => {
    if (!ct || ct === null || !slug) return;
    const updateUrl = () => {
      const logoVersion = logoVersionFromStorage(ct.logo);
      applyCtPageMeta({
        name: ct.name,
        description: ct.description,
        logoUrl: ct.logo,
        slug,
        logoVersion,
        primaryColor: ct.primaryColor,
      });
      upsertManifestHref(buildPwaManifestHref(slug, logoVersion));
    };
    window.addEventListener("popstate", updateUrl);
    return () => window.removeEventListener("popstate", updateUrl);
  }, [ct, slug]);

  return null;
}
