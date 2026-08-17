import { useQuery } from "convex/react";
import { api } from "@convex/_generated/api";

export function usePublicCtByDomain(subdomain?: string, customDomain?: string) {
  return useQuery(
    api.cts.getByDomain,
    customDomain
      ? { domain: customDomain, isCustom: true, minimal: true }
      : subdomain
        ? { domain: subdomain, minimal: true }
        : "skip",
  );
}
