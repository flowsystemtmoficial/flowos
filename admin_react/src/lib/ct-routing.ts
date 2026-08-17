import type { CtDomainInfo } from "@/lib/ct-domain";

export type CtRoutingContext = {
  subdomain: string;
  isCustomDomain: boolean;
  isCTSubdomain: boolean;
  isCTCustomDomain: boolean;
  isAdminSubdomain: boolean;
  customDomainHostname: string | undefined;
};

export function getCtRoutingContext(domain: CtDomainInfo): CtRoutingContext {
  const { subdomain, isCustom, hasCtContext } = domain;

  if (!hasCtContext || !subdomain) {
    return {
      subdomain: "",
      isCustomDomain: false,
      isCTSubdomain: false,
      isCTCustomDomain: false,
      isAdminSubdomain: false,
      customDomainHostname: undefined,
    };
  }

  if (isCustom) {
    return {
      subdomain,
      isCustomDomain: true,
      isCTSubdomain: false,
      isCTCustomDomain: true,
      isAdminSubdomain: false,
      customDomainHostname: subdomain,
    };
  }

  const isAdminSubdomain = subdomain === "admin";
  const isCTSubdomain = subdomain !== "admin" && subdomain !== "app";

  return {
    subdomain,
    isCustomDomain: false,
    isCTSubdomain,
    isCTCustomDomain: false,
    isAdminSubdomain,
    customDomainHostname: undefined,
  };
}
