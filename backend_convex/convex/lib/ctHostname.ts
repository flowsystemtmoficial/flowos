import type { QueryCtx } from "../_generated/server";
import type { Doc } from "../_generated/dataModel";

export function customDomainLookupVariants(domain: string): string[] {
  const normalized = domain.toLowerCase().trim();
  const variants = [normalized];
  if (normalized.startsWith("www.")) {
    variants.push(normalized.slice(4));
  } else if (normalized.includes(".")) {
    variants.push(`www.${normalized}`);
  }
  return [...new Set(variants)];
}

export function isCustomDomainActive(ct: {
  customDomainStatus?: "pending" | "active" | "none";
}): boolean {
  return ct.customDomainStatus === "active" || ct.customDomainStatus === undefined;
}

/** Resolve CT pelo Host HTTP (subdomínio FightFlow ou domínio customizado). */
export async function resolveCtFromHostname(
  ctx: QueryCtx,
  hostname: string,
): Promise<Doc<"cts"> | null> {
  const host = hostname.split(":")[0].toLowerCase().trim();

  if (host.endsWith("fightflowtm.com.br")) {
    const parts = host.split(".");
    if (parts.length >= 4) {
      const subdomain = parts[0];
      if (subdomain && subdomain !== "www" && subdomain !== "admin" && subdomain !== "app") {
        return await ctx.db
          .query("cts")
          .withIndex("by_subdomain", (q) => q.eq("subdomain", subdomain))
          .unique();
      }
    }
    return null;
  }

  if (host.endsWith(".localhost")) {
    const parts = host.split(".");
    if (parts.length > 1) {
      const subdomain = parts[0];
      if (subdomain && subdomain !== "www" && subdomain !== "admin" && subdomain !== "app") {
        return await ctx.db
          .query("cts")
          .withIndex("by_subdomain", (q) => q.eq("subdomain", subdomain))
          .unique();
      }
    }
    return null;
  }

  if (host === "localhost" || host.endsWith(".vercel.app")) {
    return null;
  }

  for (const lookupDomain of customDomainLookupVariants(host)) {
    const ct = await ctx.db
      .query("cts")
      .withIndex("by_custom_domain", (q) => q.eq("customDomain", lookupDomain))
      .unique();
    if (ct && isCustomDomainActive(ct)) {
      return ct;
    }
  }

  return null;
}
