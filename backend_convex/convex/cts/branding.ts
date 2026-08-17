import { v } from "convex/values";

import {
  mutation,
  query,
  type QueryCtx,
} from "../_generated/server";

import { Id, type Doc } from "../_generated/dataModel";

import {
  getUserId,
  validateCTAccess,
  generateSecureToken,
} from "../utils";

import { buildLandingTeachers } from "../instructorLanding";

import {
  countActiveStudents,
  enrichHeroStats,
  heroStatsNeedActiveCount,
} from "../lib/landingStats";


import { buildCtByDomainMinimal, buildMyCTSummary, buildMyCTLandingPage } from "../lib/ctResponses";

import {
  customDomainLookupVariants,
  isCustomDomainActive,
  resolveCtFromHostname,
} from "../lib/ctHostname";


const ctBrandingValidator = v.object({
  name: v.string(),
  description: v.optional(v.string()),
  logoUrl: v.optional(v.string()),
  primaryColor: v.optional(v.string()),
});


async function buildSocialPreviewFromCt(
  ctx: QueryCtx,
  ct: Doc<"cts">,
  lookupLabel: string,
): Promise<{
  title: string;
  description: string;
  image: string | null;
  themeColor: string | null;
}> {
  const title = ct.name?.trim() || lookupLabel;
  const description =
    ct.description?.trim() || `Conheça ${title} — artes marciais, turmas e matrículas.`;

  let image: string | null = ct.logo ?? null;
  if (image && !image.startsWith("http")) {
    try {
      image = (await ctx.storage.getUrl(image as Id<"_storage">)) || image;
    } catch {
      image = null;
    }
  }

  const hero = ct.landingPage?.hero;
  if (!image && hero?.backgroundImageId) {
    try {
      image = (await ctx.storage.getUrl(hero.backgroundImageId as Id<"_storage">)) || null;
    } catch {
      image = null;
    }
  } else if (!image && hero?.backgroundImage && hero.backgroundImage.startsWith("http")) {
    image = hero.backgroundImage;
  }

  if (image && !image.startsWith("https://") && !image.startsWith("http://")) {
    image = null;
  }

  const themeColor = ct.primaryColor?.trim() || null;

  return { title, description, image, themeColor };
}

async function resolveSocialPreview(
  ctx: QueryCtx,
  domain: string,
  isCustom: boolean,
): Promise<{
  title: string;
  description: string;
  image: string | null;
  themeColor: string | null;
} | null> {
  const variants = isCustom ? customDomainLookupVariants(domain) : [domain.toLowerCase().trim()];

  for (const lookupDomain of variants) {
    let ct;
    if (isCustom) {
      ct = await ctx.db
        .query("cts")
        .withIndex("by_custom_domain", (q) => q.eq("customDomain", lookupDomain))
        .unique();
      if (ct && !isCustomDomainActive(ct)) {
        continue;
      }
    } else {
      ct = await ctx.db
        .query("cts")
        .withIndex("by_subdomain", (q) => q.eq("subdomain", lookupDomain))
        .unique();
    }

    if (!ct) continue;

    return await buildSocialPreviewFromCt(ctx, ct, lookupDomain);
  }

  return null;
}

async function resolveStoredImageUrl(
  ctx: QueryCtx,
  value: string | undefined,
): Promise<string | undefined> {
  if (!value || value.startsWith("http") || value.startsWith("data:")) {
    return value;
  }
  try {
    return (await ctx.storage.getUrl(value as Id<"_storage">)) || value;
  } catch {
    return value;
  }
}

async function lookupCtByDomain(
  ctx: QueryCtx,
  domain: string,
  isCustom?: boolean,
): Promise<Doc<"cts"> | null> {
  const normalizedDomain = domain.toLowerCase().trim();

  if (isCustom) {
    const ct = await ctx.db
      .query("cts")
      .withIndex("by_custom_domain", (q) => q.eq("customDomain", normalizedDomain))
      .unique();
    if (ct && ct.customDomainStatus !== "active") {
      return null;
    }
    return ct;
  }

  return await ctx.db
    .query("cts")
    .withIndex("by_subdomain", (q) => q.eq("subdomain", normalizedDomain))
    .unique();
}

async function enrichCtMinimal(ctx: QueryCtx, ct: Doc<"cts">) {
  return await buildCtByDomainMinimal(ctx, ct);
}

async function enrichCtLanding(ctx: QueryCtx, ct: Doc<"cts">) {
  const landingTeachers = await buildLandingTeachers(ctx, ct._id);
  let enriched: Doc<"cts"> & { landingPage?: Doc<"cts">["landingPage"] } = {
    ...ct,
    landingPage: {
      ...(ct.landingPage ?? {}),
      teachers: landingTeachers,
    },
  };

  if (!enriched.landingPage) {
    return enriched;
  }

  const heroStats = enriched.landingPage.hero?.stats;
  const activeCount = heroStatsNeedActiveCount(heroStats)
    ? await countActiveStudents(ctx, enriched._id)
    : 0;

  enriched.logo = await resolveStoredImageUrl(ctx, enriched.logo);

  const lp = enriched.landingPage;
  if (lp.hero) {
    if (lp.hero.backgroundImageId) {
      lp.hero.backgroundImage =
        (await ctx.storage.getUrl(lp.hero.backgroundImageId)) || lp.hero.backgroundImage;
    } else if (lp.hero.backgroundImage && !lp.hero.backgroundImage.startsWith("http")) {
      lp.hero.backgroundImage =
        (await resolveStoredImageUrl(ctx, lp.hero.backgroundImage)) || lp.hero.backgroundImage;
    }
    if (lp.hero.stats) {
      lp.hero.stats = enrichHeroStats(lp.hero.stats, {
        activeCount,
        foundedYear: enriched.foundedYear,
      });
    }
  }
  if (lp.about?.image && !lp.about.image.startsWith("http")) {
    lp.about.image = (await resolveStoredImageUrl(ctx, lp.about.image)) || lp.about.image;
  }
  if (lp.testimonials) {
    for (const testimonial of lp.testimonials) {
      if (testimonial.image && !testimonial.image.startsWith("http")) {
        testimonial.image =
          (await resolveStoredImageUrl(ctx, testimonial.image)) || testimonial.image;
      }
    }
  }
  if (lp.modalities) {
    const modalityItems = Array.isArray(lp.modalities) ? lp.modalities : lp.modalities.items;
    if (modalityItems) {
      for (const modality of modalityItems) {
        if (modality.image && !modality.image.startsWith("http")) {
          modality.image = (await resolveStoredImageUrl(ctx, modality.image)) || modality.image;
        }
      }
    }
  }
  if (lp.gallery && !Array.isArray(lp.gallery) && lp.gallery.items) {
    for (const item of lp.gallery.items) {
      if (item.image && !item.image.startsWith("http")) {
        item.image = (await resolveStoredImageUrl(ctx, item.image)) || item.image;
      }
    }
  }

  return enriched;
}

async function enrichCtPublicLanding(ctx: QueryCtx, ct: Doc<"cts">) {
  const landingTeachers = await buildLandingTeachers(ctx, ct._id);
  let enriched: Doc<"cts"> & { landingPage?: Doc<"cts">["landingPage"] } = {
    ...ct,
    landingPage: {
      ...(ct.landingPage ?? {}),
      teachers: landingTeachers,
    },
  };

  if (!enriched.landingPage) {
    enriched.logo = await resolveStoredImageUrl(ctx, enriched.logo);
    return enriched;
  }

  const heroStats = enriched.landingPage.hero?.stats;
  const activeCount = heroStatsNeedActiveCount(heroStats)
    ? await countActiveStudents(ctx, enriched._id)
    : 0;

  enriched.logo = await resolveStoredImageUrl(ctx, enriched.logo);

  const lp = enriched.landingPage;
  if (lp.hero) {
    if (lp.hero.backgroundImageId) {
      lp.hero.backgroundImage =
        (await ctx.storage.getUrl(lp.hero.backgroundImageId)) || lp.hero.backgroundImage;
    } else if (lp.hero.backgroundImage && !lp.hero.backgroundImage.startsWith("http")) {
      lp.hero.backgroundImage =
        (await resolveStoredImageUrl(ctx, lp.hero.backgroundImage)) || lp.hero.backgroundImage;
    }
    if (lp.hero.stats) {
      lp.hero.stats = enrichHeroStats(lp.hero.stats, {
        activeCount,
        foundedYear: enriched.foundedYear,
      });
    }
  }

  return enriched;
}

export const getByDomain = query({
  args: {
    domain: v.string(),
    isCustom: v.optional(v.boolean()),
    minimal: v.optional(v.boolean()),
    publicLanding: v.optional(v.boolean()),
  },
  handler: async (ctx, args) => {
    const ct = await lookupCtByDomain(ctx, args.domain, args.isCustom);
    if (!ct) return null;

    if (args.minimal) {
      return await enrichCtMinimal(ctx, ct);
    }

    if (args.publicLanding) {
      return await enrichCtPublicLanding(ctx, ct);
    }

    return await enrichCtLanding(ctx, ct);
  },
});

export const getMyCtBranding = query({
  args: { token: v.optional(v.string()) },
  returns: v.union(ctBrandingValidator, v.null()),
  handler: async (ctx, args) => {
    if (!args.token) return null;
    const user = await getUserId(ctx, args.token);
    if (!user.ctId) return null;
    const ct = await ctx.db.get(user.ctId);
    if (!ct) return null;
    const enriched = await enrichCtMinimal(ctx, ct);
    return {
      name: enriched.name,
      description: enriched.description,
      logoUrl: enriched.logoUrl ?? enriched.logo,
      primaryColor: enriched.primaryColor,
    };
  },
});

export const getMyCT = query({
  args: { token: v.optional(v.string()) },
  handler: async (ctx, args) => {
    if (!args.token) return null;
    const user = await getUserId(ctx, args.token);
    if (!user.ctId) return null;
    const ct = await ctx.db.get(user.ctId);
    if (!ct) return null;
    return await buildMyCTSummary(ctx, ct, user.email);
  },
});

export const getMyCTLandingPage = query({
  args: { token: v.string() },
  handler: async (ctx, args) => {
    const user = await getUserId(ctx, args.token);
    if (!user.ctId) return null;
    const ct = await ctx.db.get(user.ctId);
    if (!ct) return null;
    if (!ct.siteEnabled) return null;
    return await buildMyCTLandingPage(ctx, ct);
  },
});

export const checkSubdomainAvailability = query({
  args: { subdomain: v.string() },
  handler: async (ctx, args) => {
    const normalizedSubdomain = args.subdomain.toLowerCase().trim();

    // Lista de subdomínios reservados
    const reserved = ["www", "admin", "api", "auth", "mail", "blog", "dev", "staging"];
    if (reserved.includes(normalizedSubdomain)) {
      return { available: false, message: "Este subdomínio é reservado." };
    }

    // Validar formato (apenas letras e números, min 2 caracteres)
    if (!/^[a-z0-9]{2,}$/.test(normalizedSubdomain)) {
      return { available: false, message: "Use apenas letras e números (mínimo 2)." };
    }

    const existing = await ctx.db
      .query("cts")
      .withIndex("by_subdomain", (q) => q.eq("subdomain", normalizedSubdomain))
      .unique();

    return { available: !existing };
  },
});

export const generateUploadUrl = mutation({
  args: { token: v.string() },
  handler: async (ctx, args) => {
    await validateCTAccess(ctx, args.token);
    return await ctx.storage.generateUploadUrl();
  },
});

export const searchByName = query({
  args: { name: v.string() },
  handler: async (ctx, args) => {
    const normalizedSearch = args.name.toLowerCase().trim();
    if (normalizedSearch.length < 3) return [];

    const cts = await ctx.db.query("cts").collect();

    return cts
      .filter((ct) => ct.name.toLowerCase().includes(normalizedSearch))
      .map((ct) => ({
        _id: ct._id,
        name: ct.name,
        subdomain: ct.subdomain,
        customDomain: ct.customDomain,
      }))
      .slice(0, 5); // Limitar a 5 resultados
  },
});

export const getSocialPreview = query({
  args: { domain: v.string(), isCustom: v.optional(v.boolean()) },
  handler: async (ctx, args) => {
    return await resolveSocialPreview(ctx, args.domain, !!args.isCustom);
  },
});

export const getSocialPreviewByHostname = query({
  args: { hostname: v.string() },
  handler: async (ctx, args) => {
    const ct = await resolveCtFromHostname(ctx, args.hostname);
    if (!ct) return null;
    const host = args.hostname.split(":")[0].toLowerCase().trim();
    return await buildSocialPreviewFromCt(ctx, ct, host);
  },
});

export const generatePublicInviteToken = mutation({
  args: { token: v.string() },
  handler: async (ctx, args) => {
    const ctId = await validateCTAccess(ctx, args.token);

    const publicInviteToken = generateSecureToken();

    await ctx.db.patch(ctId, { publicInviteToken });

    return publicInviteToken;
  },
});