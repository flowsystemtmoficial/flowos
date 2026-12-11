import { v } from "convex/values";
import {
  mutation,
  query,
  type MutationCtx,
  type QueryCtx,
} from "./_generated/server";
import { Id, type Doc } from "./_generated/dataModel";
import {
  getUserId,
  validateCTAccess,
  generateSecureToken,
  assertAdminAccess,
  assertPlatformAdminAccess,
} from "./utils";
import {
  countActiveVehicles,
  enrichHeroStats,
  heroStatValidator,
  heroStatsNeedActiveCount,
  validateFoundedYear,
  normalizeHeroStatsForSave,
} from "./lib/landingStats";
import {
  buildCtByDomainMinimal,
  buildMyCTSummary,
  buildMyCTLandingPage,
  resolveStoredImageUrl,
} from "./lib/ctResponses";

const AGENCY_SCOPED_TABLES = [
  "vehicleInstallments",
  "vehicleSales",
  "vehicleCostItems",
  "vehicles",
  "clients",
] as const;

const CT_SCOPED_TABLES = [
  "invitations",
  "onboardingEvents",
  "editorialPosts",
] as const;

async function clearAgencyScopedRecords(
  ctx: MutationCtx,
  agencyId: Id<"cts">,
  table: (typeof AGENCY_SCOPED_TABLES)[number],
) {
  const records = await ctx.db
    .query(table)
    .withIndex("by_agency", (q) => q.eq("agencyId", agencyId))
    .collect();

  for (const record of records) {
    await ctx.db.delete(record._id);
  }
}

async function clearCtScopedRecords(
  ctx: MutationCtx,
  ctId: Id<"cts">,
  table: (typeof CT_SCOPED_TABLES)[number],
) {
  const records = await ctx.db
    .query(table)
    .withIndex("by_ct", (q) => q.eq("ctId", ctId))
    .collect();

  for (const record of records) {
    await ctx.db.delete(record._id);
  }
}

async function clearVehicleModelPhotosForAgency(
  ctx: MutationCtx,
  agencyId: Id<"cts">,
) {
  const photos = await ctx.db.query("vehicleModelPhotos").collect();
  for (const photo of photos) {
    if (photo.uploadedByAgencyId === agencyId) {
      await ctx.db.delete(photo._id);
    }
  }
}

async function clearNotificationsForCtUsers(
  ctx: MutationCtx,
  ctId: Id<"cts">,
) {
  const users = await ctx.db
    .query("users")
    .withIndex("by_ct", (q) => q.eq("ctId", ctId))
    .collect();

  for (const user of users) {
    const notifications = await ctx.db
      .query("notifications")
      .withIndex("by_user", (q) => q.eq("userId", user._id))
      .collect();

    for (const notification of notifications) {
      await ctx.db.delete(notification._id);
    }
  }
}

async function resetCtOnboardingState(ctx: MutationCtx, ctId: Id<"cts">) {
  const onboarding = await ctx.db
    .query("ctOnboarding")
    .withIndex("by_ct", (q) => q.eq("ctId", ctId))
    .unique();

  if (!onboarding) return;

  await ctx.db.patch(onboarding._id, {
    status: "in_progress",
    currentStepIndex: 0,
    completedStepIds: [],
    completedAt: undefined,
    dismissedAt: undefined,
    draftCtPhone: undefined,
    draftCtFoundedYear: undefined,
    draftLandingHeroTitle: undefined,
    draftLandingHeroSubtitle: undefined,
    draftPropertyTitle: undefined,
    draftPropertyType: undefined,
    draftPropertyPurpose: undefined,
    draftPropertyPrice: undefined,
    draftPropertyNeighborhood: undefined,
    shareConfirmedAt: undefined,
  });
}

async function clearCtRelatedData(ctx: MutationCtx, ctId: Id<"cts">) {
  for (const table of AGENCY_SCOPED_TABLES) {
    await clearAgencyScopedRecords(ctx, ctId, table);
  }

  for (const table of CT_SCOPED_TABLES) {
    await clearCtScopedRecords(ctx, ctId, table);
  }

  await clearVehicleModelPhotosForAgency(ctx, ctId);
  await clearNotificationsForCtUsers(ctx, ctId);
}

/** Lista mínima de CTs (para filtros no admin/CRM). */
export const listMinimalForAdmin = query({
  args: { adminPassword: v.string() },
  handler: async (ctx, args) => {
    await assertAdminAccess(ctx, args.adminPassword);
    const cts = await ctx.db.query("cts").order("desc").collect();
    return cts.map((ct) => ({
      _id: ct._id,
      name: ct.name,
      subdomain: ct.subdomain,
      pilotEnabled: ct.pilotEnabled ?? false,
    }));
  },
});

export const updateCT = mutation({
  args: {
    token: v.string(),
    name: v.optional(v.string()),
    ownerName: v.optional(v.string()),
    phone: v.optional(v.string()),
    subdomain: v.optional(v.string()),
    description: v.optional(v.string()),
    logoUrl: v.optional(v.string()),
    primaryColor: v.optional(v.string()),
    secondaryColor: v.optional(v.string()),
    address: v.optional(v.string()),
    logo: v.optional(v.string()),
    email: v.optional(v.string()),
    instagram: v.optional(v.string()),
    facebook: v.optional(v.string()),
    youtube: v.optional(v.string()),
    foundedYear: v.optional(v.number()),
    creci: v.optional(v.string()),
    creciState: v.optional(v.string()),
    whatsapp: v.optional(v.string()),
    pilotEnabled: v.optional(v.boolean()),
    pilotDurationDays: v.optional(v.number()),
    status: v.optional(v.union(v.literal("active"), v.literal("inactive"))),
    dashboardBanner: v.optional(
      v.object({
        backgroundImage: v.optional(v.string()),
        backgroundImageId: v.optional(v.id("_storage")),
      }),
    ),
    landingPage: v.optional(v.object({
      hero: v.optional(v.object({
        tagline: v.optional(v.string()),
        title: v.optional(v.string()),
        subtitle: v.optional(v.string()),
        backgroundImage: v.optional(v.string()),
        backgroundImageId: v.optional(v.id("_storage")),
        stats: v.optional(v.array(heroStatValidator)),
      })),
      about: v.optional(v.object({
        title: v.string(),
        subtitle: v.optional(v.string()),
        description: v.string(),
        image: v.optional(v.string()),
        badgeYear: v.optional(v.string()),
        badgeLabel: v.optional(v.string()),
        features: v.optional(v.array(v.object({
          title: v.string(),
          description: v.string(),
          icon: v.optional(v.string()),
        }))),
      })),
      contact: v.optional(v.object({
        whatsapp: v.optional(v.string()),
        googleMapsUrl: v.optional(v.string()),
      })),
    })),
  },
  handler: async (ctx, args) => {
    const ctId = await validateCTAccess(ctx, args.token);

    // Validar se o subdomínio já existe
    if (args.subdomain) {
      const normalizedSubdomain = args.subdomain.toLowerCase().trim();
      const existing = await ctx.db
        .query("cts")
        .withIndex("by_subdomain", (q) => q.eq("subdomain", normalizedSubdomain))
        .unique();
      
      if (existing && existing._id !== ctId) {
        throw new Error("Este subdomínio já está em uso.");
      }
      args.subdomain = normalizedSubdomain;
    }

    if (args.foundedYear !== undefined) {
      validateFoundedYear(args.foundedYear);
    }

    const { token, ...rest } = args;
    const patchData: Record<string, any> = { ...rest };

    if (typeof args.pilotEnabled === "boolean") {
      patchData.pilotEnabled = args.pilotEnabled;
      if (args.pilotEnabled) {
        patchData.pilotStartedAt = Date.now();
      }
    }

    if (typeof args.pilotDurationDays === "number") {
      const durationDays = Math.max(1, Math.floor(args.pilotDurationDays));
      patchData.pilotDurationDays = durationDays;
      const startsAt =
        typeof patchData.pilotStartedAt === "number"
          ? patchData.pilotStartedAt
          : Date.now();
      patchData.pilotEndsAt = startsAt + durationDays * 24 * 60 * 60 * 1000;
    }

    if (patchData.landingPage?.hero?.stats) {
      patchData.landingPage = {
        ...patchData.landingPage,
        hero: {
          ...patchData.landingPage.hero,
          stats: normalizeHeroStatsForSave(patchData.landingPage.hero.stats),
        },
      };
    }

    if (args.dashboardBanner !== undefined) {
      const ct = await ctx.db.get(ctId);
      const merged = {
        ...ct?.dashboardBanner,
        ...args.dashboardBanner,
      };
      const hasImage =
        !!merged.backgroundImageId ||
        !!(merged.backgroundImage && merged.backgroundImage.trim());
      patchData.dashboardBanner = hasImage ? merged : undefined;
    }

    await ctx.db.patch(ctId, patchData);
  },
});

async function resolveSocialPreview(
  ctx: QueryCtx,
  slug: string,
): Promise<{
  title: string;
  description: string;
  image: string | null;
  themeColor: string | null;
} | null> {
  const lookupSlug = slug.toLowerCase().trim();
  const ct = await ctx.db
    .query("cts")
    .withIndex("by_subdomain", (q) => q.eq("subdomain", lookupSlug))
    .unique();

  if (!ct) return null;

  const title = ct.name?.trim() || lookupSlug;
  const description =
    ct.description?.trim() ||
    `Conheça ${title} — imóveis, corretores e atendimento personalizado.`;

  let image: string | null = ct.logo ?? ct.logoUrl ?? null;
  if (image) {
    const resolved = await resolveStoredImageUrl(ctx, image);
    image =
      resolved &&
      (resolved.startsWith("https://") || resolved.startsWith("http://"))
        ? resolved
        : null;
  }

  const hero = ct.landingPage?.hero;
  if (!image && hero?.backgroundImageId) {
    try {
      image =
        (await ctx.storage.getUrl(hero.backgroundImageId as Id<"_storage">)) ||
        null;
    } catch {
      image = null;
    }
  } else if (
    !image &&
    hero?.backgroundImage &&
    hero.backgroundImage.startsWith("http")
  ) {
    image = hero.backgroundImage;
  }

  if (image && !image.startsWith("https://") && !image.startsWith("http://")) {
    image = null;
  }

  const themeColor = ct.primaryColor?.trim() || null;

  return { title, description, image, themeColor };
}

/** Metadados para Open Graph (WhatsApp, Facebook). */
export const getSocialPreview = query({
  args: { slug: v.string(), domain: v.optional(v.string()) },
  handler: async (ctx, args) => {
    return await resolveSocialPreview(ctx, args.slug || args.domain || "");
  },
});

async function lookupCtBySlug(
  ctx: QueryCtx,
  slug: string,
): Promise<Doc<"cts"> | null> {
  const normalized = slug.toLowerCase().trim();
  return await ctx.db
    .query("cts")
    .withIndex("by_subdomain", (q) => q.eq("subdomain", normalized))
    .unique();
}

async function enrichCtMinimal(ctx: QueryCtx, ct: Doc<"cts">) {
  return await buildCtByDomainMinimal(ctx, ct);
}

async function enrichCtLanding(ctx: QueryCtx, ct: Doc<"cts">) {
  let enriched: Doc<"cts"> = { ...ct };

  if (!enriched.landingPage) {
    enriched.logo = await resolveStoredImageUrl(ctx, enriched.logo);
    return enriched;
  }

  const heroStats = enriched.landingPage.hero?.stats;
  const activeCount = heroStatsNeedActiveCount(heroStats)
    ? await countActiveVehicles(ctx, enriched._id)
    : 0;

  enriched.logo = await resolveStoredImageUrl(ctx, enriched.logo);

  const lp = enriched.landingPage;
  if (lp.hero) {
    if (lp.hero.backgroundImageId) {
      lp.hero.backgroundImage =
        (await ctx.storage.getUrl(lp.hero.backgroundImageId)) ||
        lp.hero.backgroundImage;
    } else if (
      lp.hero.backgroundImage &&
      !lp.hero.backgroundImage.startsWith("http")
    ) {
      lp.hero.backgroundImage =
        (await resolveStoredImageUrl(ctx, lp.hero.backgroundImage)) ||
        lp.hero.backgroundImage;
    }
    if (lp.hero.stats) {
      lp.hero.stats = enrichHeroStats(lp.hero.stats, {
        activeCount,
        foundedYear: enriched.foundedYear,
      });
    }
  }
  if (lp.about?.image && !lp.about.image.startsWith("http")) {
    lp.about.image =
      (await resolveStoredImageUrl(ctx, lp.about.image)) || lp.about.image;
  }

  return enriched;
}

/** Landing pública: hero/logo; demais imagens via getFileUrl no cliente (lazy). */
async function enrichCtPublicLanding(ctx: QueryCtx, ct: Doc<"cts">) {
  let enriched: Doc<"cts"> = { ...ct };

  if (!enriched.landingPage) {
    enriched.logo = await resolveStoredImageUrl(ctx, enriched.logo);
    return enriched;
  }

  const heroStats = enriched.landingPage.hero?.stats;
  const activeCount = heroStatsNeedActiveCount(heroStats)
    ? await countActiveVehicles(ctx, enriched._id)
    : 0;

  enriched.logo = await resolveStoredImageUrl(ctx, enriched.logo);

  const lp = enriched.landingPage;
  if (lp.hero) {
    if (lp.hero.backgroundImageId) {
      lp.hero.backgroundImage =
        (await ctx.storage.getUrl(lp.hero.backgroundImageId)) ||
        lp.hero.backgroundImage;
    } else if (
      lp.hero.backgroundImage &&
      !lp.hero.backgroundImage.startsWith("http")
    ) {
      lp.hero.backgroundImage =
        (await resolveStoredImageUrl(ctx, lp.hero.backgroundImage)) ||
        lp.hero.backgroundImage;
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

export const getBySlug = query({
  args: {
    slug: v.string(),
    minimal: v.optional(v.boolean()),
    publicLanding: v.optional(v.boolean()),
  },
  handler: async (ctx, args) => {
    const ct = await lookupCtBySlug(ctx, args.slug);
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

/** Resumo leve do CT do admin (layout, dashboard, listagens). */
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

/** Landing page resolvida (editor, perfil, onboarding). */
export const getMyCTLandingPage = query({
  args: { token: v.string() },
  handler: async (ctx, args) => {
    const user = await getUserId(ctx, args.token);
    if (!user.ctId) return null;
    const ct = await ctx.db.get(user.ctId);
    if (!ct) return null;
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

export const generatePublicInviteToken = mutation({
  args: { token: v.string() },
  handler: async (ctx, args) => {
    const ctId = await validateCTAccess(ctx, args.token);

    const publicInviteToken = generateSecureToken();
    
    await ctx.db.patch(ctId, { publicInviteToken });
    
    return publicInviteToken;
  },
});

export const resetCT = mutation({
  args: {
    adminPassword: v.string(),
    ctId: v.id("cts"),
  },
  handler: async (ctx, args) => {
    await assertPlatformAdminAccess(ctx, args.adminPassword);

    const ct = await ctx.db.get(args.ctId);
    if (!ct) throw new Error("Centro de Treinamento não encontrado.");

    await clearCtRelatedData(ctx, args.ctId);
    await resetCtOnboardingState(ctx, args.ctId);

    // Reset CT main data
    await ctx.db.patch(args.ctId, {
      foundedYear: undefined,
      description: undefined,
      logoUrl: undefined,
      logo: undefined,
      address: undefined,
      email: undefined,
      instagram: undefined,
      facebook: undefined,
      youtube: undefined,
      landingPage: undefined,
      publicInviteToken: undefined,
    });

    await ctx.db.insert("auditLogs", {
      action: "ct_reset",
      details: `Centro de Treinamento ${ct.name} foi resetado para o estado inicial.`,
      createdAt: Date.now(),
    });

    return { success: true };
  },
});

export const deleteCT = mutation({
  args: {
    adminPassword: v.string(),
    ctId: v.id("cts"),
  },
  handler: async (ctx, args) => {
    await assertPlatformAdminAccess(ctx, args.adminPassword);

    const ct = await ctx.db.get(args.ctId);
    if (!ct) throw new Error("Centro de Treinamento não encontrado.");

    await clearCtRelatedData(ctx, args.ctId);

    const onboarding = await ctx.db
      .query("ctOnboarding")
      .withIndex("by_ct", (q) => q.eq("ctId", args.ctId))
      .unique();

    if (onboarding) {
      await ctx.db.delete(onboarding._id);
    }

    // Delete users associated with this CT
    const users = await ctx.db
      .query("users")
      .withIndex("by_ct", (q) => q.eq("ctId", args.ctId))
      .collect();
    
    for (const user of users) {
      // Also delete sessions for these users
      const sessions = await ctx.db
        .query("sessions")
        .withIndex("by_user", (q) => q.eq("userId", user._id))
        .collect();
      
      for (const session of sessions) {
        await ctx.db.delete(session._id);
      }
      await ctx.db.delete(user._id);
    }

    // Finally delete the CT itself
    await ctx.db.delete(args.ctId);

    await ctx.db.insert("auditLogs", {
      action: "ct_deleted",
      details: `Centro de Treinamento ${ct.name} e todos os dados relacionados foram excluídos.`,
      createdAt: Date.now(),
    });

    return { success: true };
  },
});

