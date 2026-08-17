import { v } from "convex/values";

import {
  mutation,
  query,
  internalQuery,
  type QueryCtx,
  type MutationCtx,
} from "../_generated/server";

import { Id, type Doc } from "../_generated/dataModel";

import {
  getUserId,
  validateCTAccess,
  assertAdminAccess,
  assertPlatformAdminAccess,
  assertSiteEnabled,
} from "../utils";


import {
  validateFoundedYear,
  normalizeHeroStatsForSave,
} from "../lib/landingStats";

import { landingPageValidator } from "../lib/landingPage";



const brandedLauncherCtValidator = v.object({
  subdomain: v.string(),
  name: v.string(),
  launcherDisplayName: v.optional(v.string()),
  logoUrl: v.optional(v.string()),
  primaryColor: v.optional(v.string()),
});


async function generateUniqueCtCode(ctx: MutationCtx): Promise<string> {
  while (true) {
    const code = Math.floor(1000 + Math.random() * 9000).toString();
    const existing = await ctx.db
      .query("cts")
      .withIndex("by_ct_code", (q) => q.eq("ctCode", code))
      .unique();
    if (!existing) {
      return code;
    }
  }
}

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





export const createCT = mutation({
  args: {
    token: v.string(),
    name: v.string(),
    ownerName: v.string(),
    phone: v.optional(v.string()),
  },
  handler: async (ctx, args) => {
    const user = await getUserId(ctx, args.token);
    const ctCode = await generateUniqueCtCode(ctx);

    const ctId = await ctx.db.insert("cts", {
      name: args.name,
      ownerName: args.ownerName,
      phone: args.phone,
      ctCode,
      status: "active",
      siteEnabled: false,
      eventsEnabled: false,
      storeEnabled: false,
      pilotEnabled: true,
      pilotStartedAt: Date.now(),
      pilotDurationDays: 30,
      pilotEndsAt: Date.now() + 30 * 24 * 60 * 60 * 1000,
      createdAt: Date.now(),
    });

    await ctx.db.patch(user._id, { ctId });

    return ctId;
  },
});

export const updateCT = mutation({
  args: {
    token: v.string(),
    name: v.optional(v.string()),
    ownerName: v.optional(v.string()),
    phone: v.optional(v.string()),
    subdomain: v.optional(v.string()),
    customDomain: v.optional(v.string()),
    customDomainStatus: v.optional(
      v.union(v.literal("pending"), v.literal("active"), v.literal("none")),
    ),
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
    foundedYear: v.optional(v.union(v.number(), v.null())),
    modalities: v.optional(v.array(v.string())),
    customTargetAudiences: v.optional(v.array(v.string())),
    facialAttendanceEnabled: v.optional(v.boolean()),
    eventsEnabled: v.optional(v.boolean()),
    storeEnabled: v.optional(v.boolean()),
    siteEnabled: v.optional(v.boolean()),
    sponsorsEnabled: v.optional(v.boolean()),
    couponsEnabled: v.optional(v.boolean()),
    googleMapsUrl: v.optional(v.string()),
    defaultSponsors: v.optional(
      v.array(
        v.object({
          name: v.optional(v.string()),
          storageId: v.id("_storage"),
        }),
      ),
    ),
    pilotEnabled: v.optional(v.boolean()),
    pilotDurationDays: v.optional(v.number()),
    status: v.optional(v.union(v.literal("active"), v.literal("inactive"))),
    landingPage: v.optional(landingPageValidator),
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

    // Validar se o domínio customizado já existe
    if (args.customDomain) {
      const normalizedCustomDomain = args.customDomain.toLowerCase().trim();
      const existing = await ctx.db
        .query("cts")
        .withIndex("by_custom_domain", (q) => q.eq("customDomain", normalizedCustomDomain))
        .unique();

      if (existing && existing._id !== ctId) {
        throw new Error("Este domínio customizado já está em uso.");
      }
      args.customDomain = normalizedCustomDomain;
    }

    if (args.foundedYear !== undefined && args.foundedYear !== null) {
      validateFoundedYear(args.foundedYear);
    }

    if (args.landingPage !== undefined) {
      await assertSiteEnabled(ctx, ctId);
    }

    const { token, ...rest } = args;
    const patchData: Record<string, any> = { ...rest };

    if (args.foundedYear === null) {
      patchData.foundedYear = undefined;
    }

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
        typeof patchData.pilotStartedAt === "number" ? patchData.pilotStartedAt : Date.now();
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

    if (args.googleMapsUrl !== undefined) {
      const ct = await ctx.db.get(ctId);
      if (ct) {
        patchData.landingPage = {
          ...(patchData.landingPage ?? ct.landingPage ?? {}),
          contact: {
            ...(patchData.landingPage?.contact ?? ct.landingPage?.contact ?? {}),
            googleMapsUrl: args.googleMapsUrl,
          },
        };
      }
    }

    await ctx.db.patch(ctId, patchData);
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

    // Delete related records in other tables
    const tablesWithCTId = [
      "plans",
      "categories",
      "students",
      "payments",
      "discountCoupons",
      "discountCouponUses",
      "charges",
      "studentInvites",
      "ctOnboarding",
      "onboardingEvents",
      "editorialPosts",
      "enrollments",
      "invitations",
    ];

    for (const table of tablesWithCTId) {
      const records = await ctx.db
        .query(table as any)
        .withIndex("by_ct", (q: any) => q.eq("ctId", args.ctId))
        .collect();

      for (const record of records) {
        await ctx.db.delete(record._id);
      }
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

export const resetCT = mutation({
  args: {
    adminPassword: v.string(),
    ctId: v.id("cts"),
  },
  handler: async (ctx, args) => {
    await assertPlatformAdminAccess(ctx, args.adminPassword);

    const ct = await ctx.db.get(args.ctId);
    if (!ct) throw new Error("Centro de Treinamento não encontrado.");

    // Delete related records in other tables (EXCEPT users and onboarding state)
    // We want to keep the owner user so they can still log in
    const tablesToClear = [
      "plans",
      "categories",
      "students",
      "payments",
      "discountCoupons",
      "discountCouponUses",
      "charges",
      "studentInvites",
      "onboardingEvents",
      "editorialPosts",
      "enrollments",
      "invitations",
    ];

    for (const table of tablesToClear) {
      const records = await ctx.db
        .query(table as any)
        .withIndex("by_ct", (q: any) => q.eq("ctId", args.ctId))
        .collect();

      for (const record of records) {
        await ctx.db.delete(record._id);
      }
    }

    // Reset Onboarding State
    const onboarding = await ctx.db
      .query("ctOnboarding")
      .withIndex("by_ct", (q) => q.eq("ctId", args.ctId))
      .unique();

    if (onboarding) {
      await ctx.db.patch(onboarding._id, {
        status: "in_progress",
        currentStepIndex: 0,
        completedStepIds: [],
        completedAt: undefined,
        draftPlanName: undefined,
        draftPlanDescription: undefined,
        draftPlanAmount: undefined,
        draftTurmaName: undefined,
        draftTurmaSchedule: undefined,
        draftTurmaTime: undefined,
        draftTurmaTarget: undefined,
        draftTurmaIcon: undefined,
        draftCtPhone: undefined,
        draftCtFoundedYear: undefined,
        draftLandingHeroTitle: undefined,
        draftLandingHeroSubtitle: undefined,
      });
    }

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

export const getPublicById = query({
  args: { ctId: v.id("cts") },
  handler: async (ctx, args) => {
    const ct = await ctx.db.get(args.ctId);
    if (!ct) return null;
    return {
      _id: ct._id,
      name: ct.name,
      subdomain: ct.subdomain,
      customDomain: ct.customDomain,
      logo: ct.logoUrl ?? ct.logo ?? null,
    };
  },
});

export const getCtByCode = query({
  args: { code: v.string() },
  handler: async (ctx, args) => {
    const ct = await ctx.db
      .query("cts")
      .withIndex("by_ct_code", (q) => q.eq("ctCode", args.code))
      .unique();
    if (!ct) return null;
    return {
      _id: ct._id,
      name: ct.name,
      subdomain: ct.subdomain,
    };
  },
});

export const listMinimalForAdmin = query({
  args: { adminPassword: v.string() },
  handler: async (ctx, args) => {
    await assertAdminAccess(ctx, args.adminPassword);
    const cts = await ctx.db.query("cts").order("desc").collect();
    return cts.map((ct) => ({
      _id: ct._id,
      name: ct.name,
      subdomain: ct.subdomain,
      customDomain: ct.customDomain,
      pilotEnabled: ct.pilotEnabled ?? false,
      facialAttendanceEnabled: ct.facialAttendanceEnabled ?? false,
      facialPublicRegistrationEnabled: ct.facialPublicRegistrationEnabled ?? false,
      eventsEnabled: ct.eventsEnabled !== false,
      storeEnabled: ct.storeEnabled ?? false,
      siteEnabled: ct.siteEnabled ?? false,
      couponsEnabled: ct.couponsEnabled !== false,
      brandedLauncher: ct.brandedLauncher ?? false,
    }));
  },
});

export const getInternalCT = internalQuery({
  args: { id: v.id("cts") },
  handler: async (ctx, args) => {
    return await ctx.db.get(args.id);
  },
});

export const getInternalCTByToken = internalQuery({
  args: { token: v.string() },
  handler: async (ctx, args) => {
    const user = await getUserId(ctx, args.token);
    return user.ctId;
  },
});

export const populateMissingCtCodes = mutation({
  args: {},
  handler: async (ctx) => {
    const cts = await ctx.db.query("cts").collect();
    let updatedCount = 0;
    for (const ct of cts) {
      if (!ct.ctCode) {
        const code = await generateUniqueCtCode(ctx);
        await ctx.db.patch(ct._id, { ctCode: code });
        updatedCount++;
      }
    }
    return { updatedCount };
  },
});

export const listBrandedLauncherCts = query({
  args: {},
  returns: v.array(brandedLauncherCtValidator),
  handler: async (ctx) => {
    const cts = await ctx.db.query("cts").collect();
    const branded = cts.filter((ct) => ct.brandedLauncher === true && ct.subdomain?.trim());

    return await Promise.all(
      branded.map(async (ct) => {
        const logo = await resolveStoredImageUrl(ctx, ct.logo);
        const logoUrl = await resolveStoredImageUrl(ctx, ct.logoUrl);
        return {
          subdomain: ct.subdomain!.trim().toLowerCase(),
          name: ct.name,
          launcherDisplayName: ct.launcherDisplayName,
          logoUrl: logoUrl ?? logo ?? ct.logoUrl,
          primaryColor: ct.primaryColor,
        };
      }),
    );
  },
});