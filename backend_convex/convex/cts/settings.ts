import { v } from "convex/values";

import {
  mutation,
  query,
  type QueryCtx,
} from "../_generated/server";

import { Id, type Doc } from "../_generated/dataModel";

import {
  validateCTAccess,
  assertPlatformAdminAccess,
  isEventsEnabled,
  assertSiteEnabled,
} from "../utils";



import { galleryValidator } from "../lib/landingPage";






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





export const toggleFacialAttendance = mutation({
  args: {
    adminPassword: v.string(),
    ctId: v.id("cts"),
    enabled: v.boolean(),
  },
  handler: async (ctx, args) => {
    await assertPlatformAdminAccess(ctx, args.adminPassword);

    await ctx.db.patch(args.ctId, {
      facialAttendanceEnabled: args.enabled,
    });

    await ctx.db.insert("auditLogs", {
      action: "facial_attendance_toggled",
      details: `Presença facial ${args.enabled ? "ativada" : "desativada"} pelo admin.`,
      createdAt: Date.now(),
    });

    return { success: true };
  },
});

export const toggleEventsEnabled = mutation({
  args: {
    adminPassword: v.string(),
    ctId: v.id("cts"),
    enabled: v.boolean(),
  },
  handler: async (ctx, args) => {
    await assertPlatformAdminAccess(ctx, args.adminPassword);

    await ctx.db.patch(args.ctId, {
      eventsEnabled: args.enabled,
    });

    await ctx.db.insert("auditLogs", {
      action: "events_module_toggled",
      details: `Módulo de eventos ${args.enabled ? "ativado" : "desativado"} pelo admin.`,
      createdAt: Date.now(),
    });

    return { success: true };
  },
});

export const toggleStoreEnabled = mutation({
  args: {
    adminPassword: v.string(),
    ctId: v.id("cts"),
    enabled: v.boolean(),
  },
  handler: async (ctx, args) => {
    await assertPlatformAdminAccess(ctx, args.adminPassword);

    await ctx.db.patch(args.ctId, {
      storeEnabled: args.enabled,
    });

    await ctx.db.insert("auditLogs", {
      action: "store_module_toggled",
      details: `Módulo de loja ${args.enabled ? "ativado" : "desativado"} pelo admin.`,
      createdAt: Date.now(),
    });

    return { success: true };
  },
});

export const toggleBrandedLauncher = mutation({
  args: {
    adminPassword: v.string(),
    ctId: v.id("cts"),
    enabled: v.boolean(),
  },
  returns: v.object({ success: v.boolean() }),
  handler: async (ctx, args) => {
    await assertPlatformAdminAccess(ctx, args.adminPassword);

    await ctx.db.patch(args.ctId, {
      brandedLauncher: args.enabled,
    });

    await ctx.db.insert("auditLogs", {
      action: "branded_launcher_toggled",
      details: `App na gaveta (ícone/nome) ${args.enabled ? "ativado" : "desativado"} pelo admin.`,
      createdAt: Date.now(),
    });

    return { success: true };
  },
});

export const toggleSiteEnabled = mutation({
  args: {
    adminPassword: v.string(),
    ctId: v.id("cts"),
    enabled: v.boolean(),
  },
  handler: async (ctx, args) => {
    await assertPlatformAdminAccess(ctx, args.adminPassword);

    await ctx.db.patch(args.ctId, {
      siteEnabled: args.enabled,
    });

    await ctx.db.insert("auditLogs", {
      action: "site_module_toggled",
      details: `Módulo de site ${args.enabled ? "ativado" : "desativado"} pelo admin.`,
      createdAt: Date.now(),
    });

    return { success: true };
  },
});

export const toggleSponsorsEnabled = mutation({
  args: {
    adminPassword: v.string(),
    ctId: v.id("cts"),
    enabled: v.boolean(),
  },
  handler: async (ctx, args) => {
    await assertPlatformAdminAccess(ctx, args.adminPassword);

    await ctx.db.patch(args.ctId, {
      sponsorsEnabled: args.enabled,
    });

    await ctx.db.insert("auditLogs", {
      action: "sponsors_module_toggled",
      details: `Módulo de patrocinadores ${args.enabled ? "ativado" : "desativado"} pelo admin.`,
      createdAt: Date.now(),
    });

    return { success: true };
  },
});

export const toggleCouponsEnabled = mutation({
  args: {
    token: v.string(),
    enabled: v.boolean(),
  },
  handler: async (ctx, args) => {
    const ctId = await validateCTAccess(ctx, args.token);

    await ctx.db.patch(ctId, {
      couponsEnabled: args.enabled,
    });

    await ctx.db.insert("auditLogs", {
      action: "coupons_module_toggled",
      details: `Módulo de cupons ${args.enabled ? "ativado" : "desativado"} pelo admin do CT.`,
      createdAt: Date.now(),
    });

    return { success: true };
  },
});

export const getOnboardingBandageSettings = query({
  args: { token: v.string() },
  returns: v.union(
    v.object({
      productId: v.optional(v.id("storeProducts")),
      productName: v.optional(v.string()),
      tutorialId: v.optional(v.id("ctTutorials")),
      tutorialTitle: v.optional(v.string()),
    }),
    v.null(),
  ),
  handler: async (ctx, args) => {
    const ctId = await validateCTAccess(ctx, args.token);
    const ct = await ctx.db.get(ctId);
    if (!ct) return null;

    let productName: string | undefined;
    if (ct.onboardingBandageProductId) {
      const product = await ctx.db.get(ct.onboardingBandageProductId);
      if (product && product.ctId === ctId) {
        productName = product.name;
      }
    }

    let tutorialTitle: string | undefined;
    if (ct.onboardingBandageTutorialId) {
      const tutorial = await ctx.db.get(ct.onboardingBandageTutorialId);
      if (tutorial && tutorial.ctId === ctId) {
        tutorialTitle = tutorial.title;
      }
    }

    return {
      productId: ct.onboardingBandageProductId,
      productName,
      tutorialId: ct.onboardingBandageTutorialId,
      tutorialTitle,
    };
  },
});

export const updateOnboardingBandageSettings = mutation({
  args: {
    token: v.string(),
    productId: v.optional(v.union(v.id("storeProducts"), v.null())),
    tutorialId: v.optional(v.union(v.id("ctTutorials"), v.null())),
  },
  returns: v.object({ success: v.literal(true) }),
  handler: async (ctx, args) => {
    const ctId = await validateCTAccess(ctx, args.token);
    const ct = await ctx.db.get(ctId);
    if (!ct) throw new Error("Centro de Treinamento não encontrado.");

    const patch: {
      onboardingBandageProductId?: Id<"storeProducts"> | undefined;
      onboardingBandageTutorialId?: Id<"ctTutorials"> | undefined;
    } = {};

    if (args.productId === null) {
      patch.onboardingBandageProductId = undefined;
    } else if (args.productId !== undefined) {
      if (!ct.storeEnabled) {
        throw new Error("Ative a loja do CT para vincular um produto de bandagem.");
      }
      const product = await ctx.db.get(args.productId);
      if (!product || product.ctId !== ctId) {
        throw new Error("Produto não encontrado.");
      }
      if (!product.active) {
        throw new Error("O produto selecionado está inativo.");
      }
      patch.onboardingBandageProductId = args.productId;
    }

    if (args.tutorialId === null) {
      patch.onboardingBandageTutorialId = undefined;
    } else if (args.tutorialId !== undefined) {
      const tutorial = await ctx.db.get(args.tutorialId);
      if (!tutorial || tutorial.ctId !== ctId) {
        throw new Error("Tutorial não encontrado.");
      }
      if (!tutorial.active) {
        throw new Error("O tutorial selecionado está inativo.");
      }
      patch.onboardingBandageTutorialId = args.tutorialId;
    }

    await ctx.db.patch(ctId, patch);

    await ctx.db.insert("auditLogs", {
      action: "onboarding_bandage_settings_updated",
      details: "Configuração de onboarding pós-matrícula (bandagem) atualizada.",
      createdAt: Date.now(),
    });

    return { success: true as const };
  },
});

export const updateGallery = mutation({
  args: {
    token: v.string(),
    gallery: galleryValidator,
  },
  returns: v.null(),
  handler: async (ctx, args) => {
    const ctId = await validateCTAccess(ctx, args.token);
    await assertSiteEnabled(ctx, ctId);
    const ct = await ctx.db.get(ctId);
    if (!ct) throw new Error("Centro de Treinamento não encontrado.");

    await ctx.db.patch(ctId, {
      landingPage: {
        ...(ct.landingPage ?? {}),
        gallery: args.gallery,
      },
    });

    return null;
  },
});

export const isEventsEnabledForCt = query({
  args: { ctId: v.id("cts") },
  handler: async (ctx, args) => isEventsEnabled(ctx, args.ctId),
});

export const updateLocation = mutation({
  args: {
    token: v.string(),
    address: v.string(),
    phone: v.optional(v.string()),
    googlePlaceId: v.optional(v.string()),
    googleMapsUrl: v.optional(v.string()),
    googleBusinessName: v.optional(v.string()),
  },
  handler: async (ctx, args) => {
    const ctId = await validateCTAccess(ctx, args.token);
    const ct = await ctx.db.get(ctId);

    if (!ct) throw new Error("Centro de Treinamento não encontrado.");

    await ctx.db.patch(ctId, {
      address: args.address,
      phone: args.phone ?? ct.phone,
      googlePlaceId: args.googlePlaceId,
      googleMapsUrl: args.googleMapsUrl,
      googleBusinessName: args.googleBusinessName,
      locationConfigured: true,
      landingPage: {
        ...ct.landingPage,
        contact: {
          ...ct.landingPage?.contact,
          whatsapp: args.phone ?? ct.phone ?? ct.landingPage?.contact?.whatsapp,
          googleMapsUrl: args.googleMapsUrl ?? ct.landingPage?.contact?.googleMapsUrl,
        },
      } as any,
    });

    return { success: true };
  },
});