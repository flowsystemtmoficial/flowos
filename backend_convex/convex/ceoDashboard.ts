import { v } from "convex/values";
import { query, mutation, action } from "./_generated/server";
import { resolveStoredImageUrl } from "./lib/ctResponses";
import { hashPassword } from "./cryptoUtils";

function sanitizeLogoUrl(url: string | null | undefined): string | undefined {
  if (!url) return undefined;
  // Substitui domínios legados do Convex (ex: brave-tiger-480, notable-rook-797) pelo deployment ativo (zany-cricket-430)
  if (url.includes(".convex.cloud/api/storage/")) {
    const storagePath = url.substring(url.indexOf("/api/storage/"));
    return `https://zany-cricket-430.convex.cloud${storagePath}`;
  }
  return url;
}

export const getCeoDashboardMetrics = query({
  args: {},
  handler: async (ctx) => {
    const allCts = await ctx.db.query("cts").collect();
    let allBrokers: any[] = [];
    try {
      allBrokers = await ctx.db.query("brokers" as any).collect();
    } catch {
      allBrokers = [];
    }

    const PLAN_FEES: Record<string, number> = {
      gratuito: 0,
      starter: 67.0,
      growth: 97.0,
      pro: 147.0,
      elite: 247.0,
      "white-label": 447.0,
      solo: 97.0,
      imobiliaria: 197.0,
      enterprise: 397.0,
    };

    let fightFlowMRR = 0;
    let fightFlowAtivos = 0;
    let corretorLinkMRR = 0;
    let corretorLinkAtivos = 0;

    const formattedList: any[] = [];

    for (const ct of allCts) {
      const isCorretorLink =
        (ct as any).product === "corretorlink" ||
        (ct as any).product === "imoveis" ||
        (ct as any).type === "corretorlink" ||
        (ct as any).isCorretorLink === true ||
        !!(ct as any).creci ||
        !!(ct as any).creciState ||
        !!(ct as any).draftCreci ||
        (ct as any).foundedYear !== undefined;

      const product = isCorretorLink ? "corretorlink" : "fightflow";
      const isActive = ct.status === "active" && ct.fightflowPlanStatus !== "cancelled";
      const isPending = ct.status === "inactive" || ct.customDomainStatus === "pending";

      const rawLogo = ct.logoUrl ?? ct.logo;
      let logoUrl = await resolveStoredImageUrl(ctx, rawLogo);
      logoUrl = sanitizeLogoUrl(logoUrl);

      const isPartner = ct.isPartner ?? false;
      const rawFee = ct.fightflowPlanName ? (PLAN_FEES[ct.fightflowPlanName] ?? 197.0) : 197.0;
      const fee = isPartner ? 0.0 : rawFee;

      if (isActive) {
        if (isCorretorLink) {
          corretorLinkAtivos++;
          corretorLinkMRR += fee;
        } else {
          fightFlowAtivos++;
          fightFlowMRR += fee;
        }
      }

      formattedList.push({
        id: ct._id,
        name: ct.name,
        ownerName: ct.ownerName ?? "Mestre Responsável",
        ownerEmail: ct.email,
        ownerPhone: ct.phone,
        planName: ct.fightflowPlanName,
        ctCode: ct.ctCode,
        subdomain: ct.subdomain ?? null,
        cityState: ct.address ?? "Brasil",
        monthlyFee: fee,
        status: isActive ? "active" : isPending ? "pendingSetup" : "cancelled",
        setupFeePaid: !isPartner,
        isPartner,
        product,
        logoUrl: logoUrl ?? null,
        createdAt: ct.createdAt,
        siteEnabled: ct.siteEnabled !== false, // Defaults to true
        eventsEnabled: ct.eventsEnabled !== false,
        storeEnabled: !!ct.storeEnabled,
        sponsorsEnabled: ct.sponsorsEnabled !== false,
        couponsEnabled: ct.couponsEnabled !== false,
        facialAttendanceEnabled: !!ct.facialAttendanceEnabled,
        facialPublicRegistrationEnabled: !!ct.facialPublicRegistrationEnabled,
        vzapsEnabled: !!ct.vzapsEnabled,
        pilotEnabled: !!ct.pilotEnabled,
        tutorialsEnabled: ct.tutorialsEnabled !== false, // Defaults to true
      });
    }

    for (const broker of allBrokers) {
      const isActive = broker.status === "active" || broker.status === undefined;
      const isPartner = broker.isPartner ?? false;
      const rawFee = broker.monthlyFee ?? 197.0;
      const fee = isPartner ? 0.0 : rawFee;

      if (isActive) {
        corretorLinkAtivos++;
        corretorLinkMRR += fee;
      }

      formattedList.push({
        id: broker._id,
        name: broker.name || "Corretor / Imobiliária",
        ownerName: broker.ownerName || broker.name || "Corretor Responsável",
        ownerEmail: broker.email,
        ownerPhone: broker.phone,
        planName: broker.planName,
        subdomain: broker.subdomain ?? null,
        cityState: broker.cityState || broker.address || "Brasil",
        monthlyFee: fee,
        status: isActive ? "active" : "cancelled",
        setupFeePaid: !isPartner,
        isPartner,
        product: "corretorlink",
        logoUrl: broker.logoUrl ?? null,
        createdAt: broker.createdAt || Date.now(),
      });
    }

    const totalMRR = fightFlowMRR + corretorLinkMRR;
    const totalAtivos = fightFlowAtivos + corretorLinkAtivos;
    const pendingCts = formattedList.filter((item) => item.status === "pendingSetup");

    return {
      totalMRR,
      totalAtivos,
      fightFlowMRR,
      corretorLinkMRR,
      fightFlowAtivos,
      corretorLinkAtivos,
      // Retrocompatibilidade
      activeCount: totalAtivos,
      targetGoal: 10,
      mrr: totalMRR,
      pendingCount: pendingCts.length,
      cts: formattedList,
    };
  },
});

export const createNewCt = mutation({
  args: {
    name: v.string(),
    ownerName: v.string(),
    email: v.optional(v.string()),
    phone: v.optional(v.string()),
    subdomain: v.optional(v.string()),
    address: v.optional(v.string()),
    logoUrl: v.optional(v.string()),
    fightflowPlanName: v.optional(v.string()),
    isPartner: v.optional(v.boolean()),
    password: v.optional(v.string()),
  },
  handler: async (ctx, args) => {
    let ctCode = "";
    while (true) {
      const code = Math.floor(1000 + Math.random() * 9000).toString();
      const existing = await ctx.db
        .query("cts")
        .withIndex("by_ct_code", (q) => q.eq("ctCode", code))
        .unique();
      if (!existing) {
        ctCode = code;
        break;
      }
    }

    const cleanSubdomain = args.subdomain
      ? args.subdomain.toLowerCase().trim().replace(/[^a-z0-9-]/g, "")
      : args.name.toLowerCase().trim().replace(/[^a-z0-9-]/g, "");

    const planName = (args.fightflowPlanName || "growth") as
      | "gratuito"
      | "starter"
      | "growth"
      | "pro"
      | "elite"
      | "white-label"
      | "Plano Embaixador"
      | "Plano Fundadores";

    const ctId = await ctx.db.insert("cts", {
      name: args.name,
      ownerName: args.ownerName,
      email: args.email,
      phone: args.phone,
      subdomain: cleanSubdomain,
      address: args.address,
      logoUrl: args.logoUrl,
      logo: args.logoUrl,
      ctCode,
      status: "active",
      customDomainStatus: "none",
      fightflowPlanName: planName,
      fightflowPlanStatus: "active",
      isPartner: args.isPartner ?? false,
      siteEnabled: true,
      eventsEnabled: true,
      storeEnabled: true,
      createdAt: Date.now(),
    });

    if (args.email) {
      let hashedPassword = undefined;
      if (args.password) {
        hashedPassword = await hashPassword(args.password);
      }
      
      await ctx.db.insert("users", {
        name: args.ownerName,
        email: args.email,
        password: hashedPassword,
        ctId,
        role: "admin",
        phone: args.phone,
        isVerified: true,
        createdAt: Date.now(),
      });
    }

    return { success: true, ctId: String(ctId) };
  },
});

export const toggleCtPartnerStatus = mutation({
  args: { ctId: v.string(), isPartner: v.boolean() },
  handler: async (ctx, args) => {
    const id = ctx.db.normalizeId("cts", args.ctId);
    if (id) {
      await ctx.db.patch(id, {
        isPartner: args.isPartner,
      });
    }
    return { success: true };
  },
});

export const completeCtSetup = mutation({
  args: { ctId: v.string() },
  handler: async (ctx, args) => {
    const id = ctx.db.normalizeId("cts", args.ctId);
    if (id) {
      await ctx.db.patch(id, {
        status: "active",
        customDomainStatus: "active",
      });
    }
    return { success: true };
  },
});

export const toggleCtBlockStatus = mutation({
  args: { ctId: v.string(), block: v.boolean() },
  handler: async (ctx, args) => {
    const id = ctx.db.normalizeId("cts", args.ctId);
    if (id) {
      await ctx.db.patch(id, {
        status: args.block ? "inactive" : "active",
      });
    }
    return { success: true };
  },
});

export const updateCtDetails = mutation({
  args: {
    ctId: v.string(),
    name: v.optional(v.string()),
    ownerName: v.optional(v.string()),
    email: v.optional(v.string()),
    phone: v.optional(v.string()),
    address: v.optional(v.string()),
    subdomain: v.optional(v.string()),
    logoUrl: v.optional(v.string()),
    fightflowPlanName: v.optional(v.string()),
    isPartner: v.optional(v.boolean()),
    password: v.optional(v.string()),
    magicLinkToken: v.optional(v.string()),
    siteEnabled: v.optional(v.boolean()),
    eventsEnabled: v.optional(v.boolean()),
    storeEnabled: v.optional(v.boolean()),
    sponsorsEnabled: v.optional(v.boolean()),
    couponsEnabled: v.optional(v.boolean()),
    facialAttendanceEnabled: v.optional(v.boolean()),
    facialPublicRegistrationEnabled: v.optional(v.boolean()),
    vzapsEnabled: v.optional(v.boolean()),
    pilotEnabled: v.optional(v.boolean()),
    tutorialsEnabled: v.optional(v.boolean()),
  },
  handler: async (ctx, args) => {
    const id = ctx.db.normalizeId("cts", args.ctId);
    if (!id) return { success: false, error: "ID de CT inválido" };

    const patch: Record<string, any> = {};
    if (args.name !== undefined) patch.name = args.name;
    if (args.ownerName !== undefined) patch.ownerName = args.ownerName;
    if (args.subdomain !== undefined) patch.subdomain = args.subdomain;
    if (args.logoUrl !== undefined) {
      patch.logoUrl = args.logoUrl;
      patch.logo = args.logoUrl;
    }
    if (args.isPartner !== undefined) patch.isPartner = args.isPartner;
    if (args.phone !== undefined) patch.phone = args.phone;
    if (args.address !== undefined) patch.address = args.address;
    if (args.fightflowPlanName !== undefined) patch.fightflowPlanName = args.fightflowPlanName;
    if (args.email !== undefined) patch.email = args.email;
    if (args.siteEnabled !== undefined) patch.siteEnabled = args.siteEnabled;
    if (args.eventsEnabled !== undefined) patch.eventsEnabled = args.eventsEnabled;
    if (args.storeEnabled !== undefined) patch.storeEnabled = args.storeEnabled;
    if (args.sponsorsEnabled !== undefined) patch.sponsorsEnabled = args.sponsorsEnabled;
    if (args.couponsEnabled !== undefined) patch.couponsEnabled = args.couponsEnabled;
    if (args.facialAttendanceEnabled !== undefined) patch.facialAttendanceEnabled = args.facialAttendanceEnabled;
    if (args.facialPublicRegistrationEnabled !== undefined) patch.facialPublicRegistrationEnabled = args.facialPublicRegistrationEnabled;
    if (args.vzapsEnabled !== undefined) patch.vzapsEnabled = args.vzapsEnabled;
    if (args.pilotEnabled !== undefined) patch.pilotEnabled = args.pilotEnabled;
    if (args.tutorialsEnabled !== undefined) patch.tutorialsEnabled = args.tutorialsEnabled;

    await ctx.db.patch(id, patch);

    // Update user if email or password provided
    if (args.email || (args.password && args.password.trim() !== "")) {
      const adminUser = await ctx.db
        .query("users")
        .withIndex("by_ct", (q) => q.eq("ctId", id))
        .filter((q) => q.eq(q.field("role"), "admin"))
        .first();

      if (adminUser) {
        const userPatch: Record<string, any> = {};
        if (args.email !== undefined) userPatch.email = args.email;
        if (args.password !== undefined && args.password.trim() !== "") {
          userPatch.password = await hashPassword(args.password);
        }
        await ctx.db.patch(adminUser._id, userPatch);
      }
    }
    return { success: true };
  },
});

export const deleteCt = mutation({
  args: { ctId: v.string() },
  handler: async (ctx, args) => {
    const id = ctx.db.normalizeId("cts", args.ctId);
    if (id) {
      await ctx.db.delete(id);
      return { success: true };
    }
    return { success: false, error: "ID de CT não encontrado ou inválido" };
  },
});

export const createMercadoPagoPixCharge = action({
  args: {
    ctId: v.string(),
    amount: v.number(),
    description: v.string(),
    payerEmail: v.optional(v.string()),
    payerName: v.optional(v.string()),
  },
  handler: async (ctx, args) => {
    const accessToken =
      process.env.PLATFORM_MERCADOPAGO_ACCESS_TOKEN ||
      process.env.MERCADOPAGO_ACCESS_TOKEN;

    if (!accessToken) {
      return {
        success: false,
        error: "PLATFORM_MERCADOPAGO_ACCESS_TOKEN não configurado no Convex.",
      };
    }

    try {
      const response = await fetch("https://api.mercadopago.com/v1/payments", {
        method: "POST",
        headers: {
          Authorization: `Bearer ${accessToken}`,
          "Content-Type": "application/json",
          "X-Idempotency-Key": `flowsystem_${args.ctId}_${Date.now()}`,
        },
        body: JSON.stringify({
          transaction_amount: args.amount,
          description: args.description,
          payment_method_id: "pix",
          payer: {
            email: args.payerEmail || "financeiro@fightflow.com.br",
            first_name: args.payerName || "Inquilino",
            last_name: "FlowSystem",
          },
          date_of_expiration: new Date(Date.now() + 30 * 60 * 1000).toISOString(),
        }),
      });

      if (!response.ok) {
        const errData = (await response.json().catch(() => ({}))) as any;
        return {
          success: false,
          error: errData.message || `Erro HTTP ${response.status}`,
        };
      }

      const data = (await response.json()) as any;
      const transactionData = data.point_of_interaction?.transaction_data;

      return {
        success: true,
        paymentId: String(data.id),
        status: data.status,
        qrCode: transactionData?.qr_code,
        qrCodeBase64: transactionData?.qr_code_base64,
        ticketUrl: transactionData?.ticket_url,
      };
    } catch (e: any) {
      return {
        success: false,
        error: e.message || "Erro de conexão com Mercado Pago",
      };
    }
  },
});

export const checkMercadoPagoPaymentStatus = action({
  args: {
    paymentId: v.string(),
  },
  handler: async (ctx, args) => {
    const accessToken =
      process.env.PLATFORM_MERCADOPAGO_ACCESS_TOKEN ||
      process.env.MERCADOPAGO_ACCESS_TOKEN;

    if (!accessToken) {
      return {
        success: false,
        error: "Token do Mercado Pago não configurado no Convex.",
      };
    }

    try {
      const response = await fetch(
        `https://api.mercadopago.com/v1/payments/${args.paymentId}`,
        {
          headers: {
            Authorization: `Bearer ${accessToken}`,
          },
        }
      );

      if (!response.ok) {
        return { success: false, error: `HTTP ${response.status}` };
      }

      const data = (await response.json()) as any;
      return {
        success: true,
        status: data.status,
        isApproved: data.status === "approved",
      };
    } catch (e: any) {
      return { success: false, error: e.message };
    }
  },
});
