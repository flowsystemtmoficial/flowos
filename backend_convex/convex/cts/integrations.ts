import { v } from "convex/values";

import {
  mutation,
  query,
  internalMutation,
  type QueryCtx,
} from "../_generated/server";

import { Id, type Doc } from "../_generated/dataModel";

import {
  validateCTAccess,
} from "../utils";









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





export const getMercadoPagoStatus = query({
  args: { token: v.string() },
  returns: v.object({
    configured: v.boolean(),
    publicKey: v.optional(v.string()),
  }),
  handler: async (ctx, args) => {
    const ctId = await validateCTAccess(ctx, args.token);
    const ct = await ctx.db.get(ctId);
    if (!ct) {
      throw new Error("CT não encontrado.");
    }
    return {
      configured: !!ct.mercadopagoAccessToken,
      publicKey: ct.mercadopagoPublicKey,
    };
  },
});

export const updateMercadoPagoCredentials = mutation({
  args: {
    token: v.string(),
    accessToken: v.optional(v.union(v.string(), v.null())),
    publicKey: v.optional(v.union(v.string(), v.null())),
  },
  returns: v.object({ success: v.boolean() }),
  handler: async (ctx, args) => {
    const ctId = await validateCTAccess(ctx, args.token);
    const ct = await ctx.db.get(ctId);
    if (!ct) {
      throw new Error("CT não encontrado.");
    }

    const trimmedAccessToken = args.accessToken?.trim();
    const trimmedPublicKey = args.publicKey?.trim();

    await ctx.db.patch(ctId, {
      mercadopagoAccessToken: trimmedAccessToken ? trimmedAccessToken : undefined,
      mercadopagoPublicKey: trimmedPublicKey ? trimmedPublicKey : undefined,
    });

    await ctx.db.insert("auditLogs", {
      action: "mercadopago_credentials_updated",
      details: "Credenciais do Mercado Pago do CT atualizadas pelo admin.",
      createdAt: Date.now(),
    });

    return { success: true };
  },
});

export const getMercadoPagoOAuthUrl = query({
  args: { token: v.string() },
  returns: v.string(),
  handler: async (ctx, args) => {
    const ctId = await validateCTAccess(ctx, args.token);
    const clientId = process.env.MERCADOPAGO_CLIENT_ID;
    if (!clientId) {
      throw new Error("MERCADOPAGO_CLIENT_ID não configurado no servidor.");
    }
    // Usa CONVEX_SITE_URL configurado no ambiente
    const siteUrl = process.env.CONVEX_SITE_URL;
    if (!siteUrl) {
      throw new Error("CONVEX_SITE_URL não configurado no servidor.");
    }
    const redirectUri = `${siteUrl}/api/oauth/mercadopago`;
    return `https://auth.mercadopago.com/authorization?client_id=${clientId}&response_type=code&platform_id=mp&state=${ctId}&redirect_uri=${encodeURIComponent(redirectUri)}`;
  },
});

export const updateMercadoPagoCredentialsFromOAuth = internalMutation({
  args: {
    ctId: v.id("cts"),
    accessToken: v.string(),
    publicKey: v.string(),
    mercadopagoUserId: v.number(),
    mercadopagoRefreshToken: v.optional(v.string()),
  },
  returns: v.object({ success: v.boolean() }),
  handler: async (ctx, args) => {
    const ct = await ctx.db.get(args.ctId);
    if (!ct) {
      throw new Error("CT não encontrado.");
    }

    await ctx.db.patch(args.ctId, {
      mercadopagoAccessToken: args.accessToken,
      mercadopagoPublicKey: args.publicKey,
    });

    await ctx.db.insert("auditLogs", {
      action: "mercadopago_credentials_oauth_updated",
      details: `Credenciais do Mercado Pago do CT ${ct.name} atualizadas via OAuth (User ID: ${args.mercadopagoUserId}).`,
      createdAt: Date.now(),
    });

    return { success: true };
  },
});

export const getStaticPixConfig = query({
  args: { token: v.string() },
  returns: v.object({
    pixKey: v.optional(v.string()),
    pixRecipientName: v.optional(v.string()),
    pixRecipientCpf: v.optional(v.string()),
    pixBank: v.optional(v.string()),
    pixIdentifier: v.optional(v.string()),
    pixCity: v.optional(v.string()),
    pixCopiaECola: v.optional(v.string()),
  }),
  handler: async (ctx, args) => {
    const ctId = await validateCTAccess(ctx, args.token);
    const ct = await ctx.db.get(ctId);
    if (!ct) {
      throw new Error("CT não encontrado.");
    }
    return {
      pixKey: ct.pixKey,
      pixRecipientName: ct.pixRecipientName,
      pixRecipientCpf: ct.pixRecipientCpf,
      pixBank: ct.pixBank,
      pixIdentifier: ct.pixIdentifier,
      pixCity: ct.pixCity,
      pixCopiaECola: ct.pixCopiaECola,
    };
  },
});

export const updateStaticPixConfig = mutation({
  args: {
    token: v.string(),
    pixKey: v.optional(v.union(v.string(), v.null())),
    pixRecipientName: v.optional(v.union(v.string(), v.null())),
    pixRecipientCpf: v.optional(v.union(v.string(), v.null())),
    pixBank: v.optional(v.union(v.string(), v.null())),
    pixIdentifier: v.optional(v.union(v.string(), v.null())),
    pixCity: v.optional(v.union(v.string(), v.null())),
    pixCopiaECola: v.optional(v.union(v.string(), v.null())),
  },
  returns: v.object({ success: v.boolean() }),
  handler: async (ctx, args) => {
    const ctId = await validateCTAccess(ctx, args.token);
    const ct = await ctx.db.get(ctId);
    if (!ct) {
      throw new Error("CT não encontrado.");
    }

    await ctx.db.patch(ctId, {
      pixKey: args.pixKey?.trim() || undefined,
      pixRecipientName: args.pixRecipientName?.trim() || undefined,
      pixRecipientCpf: args.pixRecipientCpf?.trim() || undefined,
      pixBank: args.pixBank?.trim() || undefined,
      pixIdentifier: args.pixIdentifier?.trim() || undefined,
      pixCity: args.pixCity?.trim() || undefined,
      pixCopiaECola: args.pixCopiaECola?.trim() || undefined,
    });

    await ctx.db.insert("auditLogs", {
      action: "static_pix_updated",
      details: "Configurações de PIX Estático do CT atualizadas pelo admin.",
      createdAt: Date.now(),
    });

    return { success: true };
  },
});

export const getVzapsConfig = query({
  args: { token: v.string() },
  returns: v.object({
    vzapsEnabled: v.boolean(),
    vzapsInstanceId: v.optional(v.string()),
    vzapsInstanceTokenConfigured: v.boolean(),
    vzapsClientTokenConfigured: v.boolean(),
    vzapsClientSecretConfigured: v.boolean(),
    vzapsLateMessageTemplate: v.optional(v.string()),
    vzapsPendingMessageTemplate: v.optional(v.string()),
  }),
  handler: async (ctx, args) => {
    const ctId = await validateCTAccess(ctx, args.token);
    const ct = await ctx.db.get(ctId);
    if (!ct) {
      throw new Error("CT não encontrado.");
    }
    
    const isGlobalConfigured = !!(
      process.env.VZAPS_INSTANCE_ID &&
      process.env.VZAPS_INSTANCE_TOKEN &&
      process.env.VZAPS_CLIENT_TOKEN &&
      process.env.VZAPS_CLIENT_SECRET
    );

    return {
      vzapsEnabled: !!ct.vzapsEnabled,
      vzapsInstanceId: ct.vzapsInstanceId,
      vzapsInstanceTokenConfigured: isGlobalConfigured,
      vzapsClientTokenConfigured: isGlobalConfigured,
      vzapsClientSecretConfigured: isGlobalConfigured,
      vzapsLateMessageTemplate: ct.vzapsLateMessageTemplate,
      vzapsPendingMessageTemplate: ct.vzapsPendingMessageTemplate,
    };
  },
});

export const updateVzapsConfig = mutation({
  args: {
    token: v.string(),
    vzapsEnabled: v.boolean(),
    vzapsInstanceId: v.optional(v.union(v.string(), v.null())),
    vzapsInstanceToken: v.optional(v.union(v.string(), v.null())),
    vzapsClientToken: v.optional(v.union(v.string(), v.null())),
    vzapsClientSecret: v.optional(v.union(v.string(), v.null())),
    vzapsLateMessageTemplate: v.optional(v.union(v.string(), v.null())),
    vzapsPendingMessageTemplate: v.optional(v.union(v.string(), v.null())),
  },
  returns: v.object({ success: v.boolean() }),
  handler: async (ctx, args) => {
    const ctId = await validateCTAccess(ctx, args.token);
    const ct = await ctx.db.get(ctId);
    if (!ct) {
      throw new Error("CT não encontrado.");
    }

    const patchObj: any = {
      vzapsEnabled: args.vzapsEnabled,
    };

    if (args.vzapsInstanceId === null) {
      // Remover a integração
      patchObj.vzapsInstanceId = undefined;
      patchObj.vzapsInstanceToken = undefined;
      patchObj.vzapsClientToken = undefined;
      patchObj.vzapsClientSecret = undefined;
    } else {
      // Salvar ou atualizar
      if (args.vzapsInstanceId !== undefined && args.vzapsInstanceId !== null) {
        patchObj.vzapsInstanceId = args.vzapsInstanceId.trim();
      }
      if (args.vzapsInstanceToken !== undefined && args.vzapsInstanceToken !== null && args.vzapsInstanceToken.trim() !== "") {
        patchObj.vzapsInstanceToken = args.vzapsInstanceToken.trim();
      }
      if (args.vzapsClientToken !== undefined && args.vzapsClientToken !== null && args.vzapsClientToken.trim() !== "") {
        patchObj.vzapsClientToken = args.vzapsClientToken.trim();
      }
      if (args.vzapsClientSecret !== undefined && args.vzapsClientSecret !== null && args.vzapsClientSecret.trim() !== "") {
        patchObj.vzapsClientSecret = args.vzapsClientSecret.trim();
      }
    }

    // Templates de mensagem customizados
    if (args.vzapsLateMessageTemplate !== undefined) {
      patchObj.vzapsLateMessageTemplate =
        args.vzapsLateMessageTemplate === null || args.vzapsLateMessageTemplate.trim() === ""
          ? undefined
          : args.vzapsLateMessageTemplate.trim();
    }
    if (args.vzapsPendingMessageTemplate !== undefined) {
      patchObj.vzapsPendingMessageTemplate =
        args.vzapsPendingMessageTemplate === null || args.vzapsPendingMessageTemplate.trim() === ""
          ? undefined
          : args.vzapsPendingMessageTemplate.trim();
    }

    await ctx.db.patch(ctId, patchObj);

    await ctx.db.insert("auditLogs", {
      action: "vzaps_config_updated",
      details: "Configurações do WhatsApp VZaps do CT atualizadas pelo admin.",
      createdAt: Date.now(),
    });

    return { success: true };
  },
});