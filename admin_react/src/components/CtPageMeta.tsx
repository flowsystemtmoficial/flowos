import { useEffect, useMemo } from "react";
import { useQuery } from "convex/react";
import { useLocation } from "wouter";
import { api } from "@convex/_generated/api";
import { applyCtPageMeta, resetPageMeta, type CtPageMetaInput } from "@/lib/ct-page-meta";
import { useAuth } from "@/hooks/use-auth";
import { useCtDomain } from "@/hooks/use-ct-domain";

function toCtPageMetaInput(unidade: {
  name: string;
  description?: string | null;
  logo?: string | null;
  logoUrl?: string | null;
  primaryColor?: string | null;
}): CtPageMetaInput {
  return {
    name: unidade.name,
    description: unidade.description,
    logoUrl: unidade.logoUrl ?? unidade.logo,
    primaryColor: unidade.primaryColor,
  };
}

/** Atualiza title e Open Graph com dados do Unidade (WhatsApp, Telegram, etc.). */
export function CtPageMeta() {
  const { token, user } = useAuth();
  const [location] = useLocation();
  const isProductPage = location.startsWith("/loja/produto/");
  const { subdomain, isCustom, hasCtContext, isLoading: domainLoading } = useCtDomain();

  const domainQueryArgs = useMemo(
    () =>
      hasCtContext
        ? {
            domain: subdomain,
            ...(isCustom ? { isCustom: true as const } : {}),
            minimal: true as const,
          }
        : null,
    [hasCtContext, subdomain, isCustom],
  );

  const domainCt = useQuery(api.cts.getByDomain, domainQueryArgs ?? "skip");

  const authCt = useQuery(
    api.cts.getMyCtBranding,
    !domainQueryArgs && token && user?.ctId ? { token } : "skip",
  );

  const activeMeta = useMemo((): CtPageMetaInput | null | undefined => {
    if (domainQueryArgs) {
      if (domainCt === undefined) return undefined;
      if (domainCt === null) return null;
      return toCtPageMetaInput(domainCt);
    }

    if (token && user?.ctId) {
      if (authCt === undefined) return undefined;
      if (authCt === null) return null;
      return authCt;
    }

    return null;
  }, [domainQueryArgs, domainCt, token, user?.ctId, authCt]);

  useEffect(() => {
    if (domainLoading) return;
    if (isProductPage) return;

    if (activeMeta === undefined) return;

    if (activeMeta === null) {
      resetPageMeta();
      return;
    }

    applyCtPageMeta(activeMeta);

    return () => {
      resetPageMeta();
    };
  }, [domainLoading, activeMeta, isProductPage]);

  useEffect(() => {
    if (!activeMeta || isProductPage) return;

    const updateUrl = () => {
      applyCtPageMeta(activeMeta);
    };
    window.addEventListener("popstate", updateUrl);
    return () => window.removeEventListener("popstate", updateUrl);
  }, [activeMeta, isProductPage]);

  return null;
}
