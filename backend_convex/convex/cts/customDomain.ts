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
  assertPlatformAdminAccess,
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





export const requestCustomDomain = mutation({
  args: {
    token: v.string(),
    domain: v.string(),
  },
  handler: async (ctx, args) => {
    const ctId = await validateCTAccess(ctx, args.token);
    const domain = args.domain.toLowerCase().trim();

    // 1. Verificar se o domínio já está em uso por outro CT
    const existing = await ctx.db
      .query("cts")
      .withIndex("by_custom_domain", (q) => q.eq("customDomain", domain))
      .unique();

    if (existing && existing._id !== ctId) {
      throw new Error("Este domínio já está em uso ou solicitado por outra academia.");
    }

    // 2. Atualizar o CT com o domínio solicitado e status pendente
    await ctx.db.patch(ctId, {
      customDomain: domain,
      customDomainStatus: "pending",
    });

    // 3. Criar log de auditoria para o administrador
    await ctx.db.insert("auditLogs", {
      action: "domain_requested",
      details: `Solicitação de domínio customizado: ${domain}`,
      userId: (await getUserId(ctx, args.token))._id,
      createdAt: Date.now(),
    });

    return { success: true };
  },
});

export const listPendingDomainRequests = query({
  args: { adminPassword: v.string() },
  handler: async (ctx, args) => {
    await assertPlatformAdminAccess(ctx, args.adminPassword);

    return await ctx.db
      .query("cts")
      .withIndex("by_custom_domain_status", (q) => q.eq("customDomainStatus", "pending"))
      .collect();
  },
});

export const listAllDomains = query({
  args: { adminPassword: v.string() },
  handler: async (ctx, args) => {
    await assertPlatformAdminAccess(ctx, args.adminPassword);

    const cts = await ctx.db
      .query("cts")
      .filter((q) => q.neq(q.field("customDomain"), undefined))
      .collect();

    return await Promise.all(
      cts.map(async (ct) => {
        const payment = ct.customDomainPaymentId
          ? await ctx.db.get(ct.customDomainPaymentId)
          : null;
        const paymentRecordStatus = payment?.status ?? null;
        const isPaymentPaid =
          ct.customDomainPaymentStatus === "paid" || paymentRecordStatus === "paid";

        return {
          ...ct,
          paymentRecordStatus,
          isPaymentPaid,
          needsPaymentConfirmation: !isPaymentPaid,
        };
      }),
    );
  },
});

export const updateDomainStatus = mutation({
  args: {
    adminPassword: v.string(),
    ctId: v.id("cts"),
    status: v.union(v.literal("pending"), v.literal("active"), v.literal("none")),
  },
  handler: async (ctx, args) => {
    await assertPlatformAdminAccess(ctx, args.adminPassword);

    if (args.status === "active") {
      const ct = await ctx.db.get(args.ctId);
      if (!ct) throw new Error("CT não encontrado");
      if (ct.customDomainPaymentStatus !== "paid") {
        throw new Error("Pagamento do domínio ainda não foi confirmado.");
      }
    }

    if (args.status === "none") {
      const ct = await ctx.db.get(args.ctId);
      if (!ct) throw new Error("CT não encontrado");

      await ctx.db.patch(args.ctId, {
        customDomain: undefined,
        customDomainStatus: undefined,
        customDomainPaymentStatus: undefined,
        customDomainPaymentId: undefined,
        customDomainPaidAt: undefined,
      });

      await ctx.db.insert("auditLogs", {
        action: "domain_removed",
        details: `Domínio removido pelo admin: ${ct.customDomain || "(sem domínio)"}`,
        createdAt: Date.now(),
      });
    } else {
      const ct = await ctx.db.get(args.ctId);
      if (!ct) throw new Error("CT não encontrado");

      await ctx.db.patch(args.ctId, {
        customDomainStatus: args.status,
      });

      const deactivated = args.status === "pending" && ct.customDomainStatus === "active";

      await ctx.db.insert("auditLogs", {
        action: deactivated ? "domain_deactivated" : "domain_status_updated",
        details: deactivated
          ? `Domínio desativado pelo admin: ${ct.customDomain || "(sem domínio)"}`
          : `Status do domínio atualizado pelo admin: ${args.status}`,
        createdAt: Date.now(),
      });
    }

    return { success: true };
  },
});

export const markDomainPaymentPaid = mutation({
  args: {
    adminPassword: v.string(),
    ctId: v.id("cts"),
  },
  handler: async (ctx, args) => {
    await assertPlatformAdminAccess(ctx, args.adminPassword);

    const ct = await ctx.db.get(args.ctId);
    if (!ct) throw new Error("CT não encontrado");
    if (!ct.customDomain) {
      throw new Error("Este CT não possui domínio solicitado.");
    }
    if (ct.customDomainPaymentStatus === "paid") {
      return { success: true, alreadyPaid: true };
    }

    const now = Date.now();

    if (ct.customDomainPaymentId) {
      const payment = await ctx.db.get(ct.customDomainPaymentId);
      if (payment) {
        await ctx.db.patch(ct.customDomainPaymentId, {
          status: "paid",
          paidAt: payment.paidAt ?? now,
          updatedAt: now,
        });
      }
    } else {
      const settings = await ctx.db.query("platformSettings").first();
      const paymentId = await ctx.db.insert("domainPayments", {
        ctId: args.ctId,
        domain: ct.customDomain,
        amount: settings?.domain_monthly_price ?? 39,
        status: "paid",
        paidAt: now,
        createdAt: now,
        updatedAt: now,
      });
      await ctx.db.patch(args.ctId, {
        customDomainPaymentId: paymentId,
      });
    }

    await ctx.db.patch(args.ctId, {
      customDomainPaymentStatus: "paid",
      customDomainPaidAt: now,
    });

    await ctx.db.insert("auditLogs", {
      action: "domain_payment_confirmed",
      details: `Pagamento de domínio marcado como efetuado pelo admin: ${ct.customDomain}`,
      createdAt: now,
    });

    return { success: true };
  },
});