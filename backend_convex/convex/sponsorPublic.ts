import { v } from "convex/values";
import { internalMutation, mutation, query } from "./_generated/server";
import type { MutationCtx } from "./_generated/server";
import type { Id } from "./_generated/dataModel";
import { resolveCtByDomain } from "./utils";
import { assertRateLimit } from "./lib/rateLimit";
import {
  buildMonthlyDueDate,
  getCurrentReferenceMonth,
  getPaymentDisplayStatus,
} from "./lib/sponsorVisibility";
import { resolveStaticPix } from "./lib/staticPix";

export const generatePublicSponsorUploadUrl = mutation({
  args: {
    domain: v.string(),
    isCustom: v.optional(v.boolean()),
  },
  handler: async (ctx, args) => {
    const ct = await resolveCtByDomain(ctx, args.domain, args.isCustom ?? false);
    if (!ct) throw new Error("Academia não encontrada.");
    await assertRateLimit(ctx, `public-upload:sponsor:${ct._id}`, {
      maxPerWindow: 20,
      message: "Limite de uploads atingido. Tente novamente em alguns minutos.",
    });
    return await ctx.storage.generateUploadUrl();
  },
});

export const getPortalContext = query({
  args: {
    domain: v.string(),
    isCustom: v.optional(v.boolean()),
  },
  handler: async (ctx, args) => {
    const ct = await resolveCtByDomain(ctx, args.domain, args.isCustom ?? false);
    if (!ct) return null;

    return {
      ctId: ct._id,
      name: ct.name,
      logoUrl: ct.logoUrl,
      primaryColor: ct.primaryColor,
      phone: ct.phone,
    };
  },
});

export const lookupByEmail = query({
  args: {
    ctId: v.id("cts"),
    email: v.string(),
  },
  handler: async (ctx, args) => {
    const email = args.email.trim().toLowerCase();
    const sponsors = await ctx.db
      .query("sponsors")
      .withIndex("by_ct_email", (q) => q.eq("ctId", args.ctId).eq("email", email))
      .collect();

    const sponsor = sponsors.find((s) => s.source === "supporter" && s.status !== "inactive");
    if (!sponsor) return null;

    const referenceMonth = getCurrentReferenceMonth();
    let payment = await ctx.db
      .query("payments")
      .withIndex("by_sponsor_reference_month", (q) =>
        q.eq("sponsorId", sponsor._id).eq("referenceMonth", referenceMonth),
      )
      .first();

    const plan = sponsor.planId ? await ctx.db.get(sponsor.planId) : null;
    const logoUrl = await ctx.storage.getUrl(sponsor.logoStorageId);

    return {
      sponsor: { ...sponsor, logoUrl },
      plan,
      payment: payment ? { ...payment, displayStatus: getPaymentDisplayStatus(payment) } : null,
      referenceMonth,
    };
  },
});

export const registerSupporter = mutation({
  args: {
    ctId: v.id("cts"),
    planId: v.id("sponsorPlans"),
    name: v.string(),
    email: v.string(),
    phone: v.optional(v.string()),
    logoStorageId: v.id("_storage"),
    website: v.optional(v.string()),
  },
  handler: async (ctx, args) => {
    const plan = await ctx.db.get(args.planId);
    if (!plan || plan.ctId !== args.ctId || !plan.active) {
      throw new Error("Plano de apoio indisponível.");
    }

    const email = args.email.trim().toLowerCase();
    const existing = await ctx.db
      .query("sponsors")
      .withIndex("by_ct_email", (q) => q.eq("ctId", args.ctId).eq("email", email))
      .filter((q) =>
        q.and(q.eq(q.field("source"), "supporter"), q.neq(q.field("status"), "inactive")),
      )
      .first();

    if (existing) {
      throw new Error(
        "Já existe um apoiador cadastrado com este e-mail. Use o portal do apoiador para pagar.",
      );
    }

    const now = Date.now();
    const all = await ctx.db
      .query("sponsors")
      .withIndex("by_ct", (q) => q.eq("ctId", args.ctId))
      .collect();

    const sponsorId = await ctx.db.insert("sponsors", {
      ctId: args.ctId,
      name: args.name.trim(),
      email,
      phone: args.phone?.trim(),
      website: args.website?.trim(),
      logoStorageId: args.logoStorageId,
      source: "supporter",
      planId: args.planId,
      status: "pending",
      paymentStatus: "pending",
      showOnSite: true,
      showOnTv: true,
      showOnFightCard: true,
      order: all.length,
      createdAt: now,
      updatedAt: now,
    });

    const referenceMonth = getCurrentReferenceMonth();
    const dueDate = buildMonthlyDueDate(referenceMonth);
    const paymentId = await ctx.db.insert("payments", {
      ctId: args.ctId,
      sponsorId,
      referenceMonth,
      type: "sponsor",
      expectedAmount: plan.amount,
      paidAmount: 0,
      dueDate,
      status: "pending",
      notes: `Cadastro apoiador - ${plan.name}`,
      createdAt: now,
      updatedAt: now,
    });

    return { sponsorId, paymentId, amount: plan.amount };
  },
});

async function prepareMonthlyPixForSupporter(
  ctx: MutationCtx,
  args: { ctId: Id<"cts">; sponsorId: Id<"sponsors"> },
) {
  const sponsor = await ctx.db.get(args.sponsorId);
  if (!sponsor || sponsor.ctId !== args.ctId || sponsor.source !== "supporter") {
    throw new Error("Apoiador não encontrado.");
  }

  const plan = sponsor.planId ? await ctx.db.get(sponsor.planId) : null;
  if (!plan?.active) throw new Error("Plano de apoio indisponível.");

  const referenceMonth = getCurrentReferenceMonth();
  let payment = await ctx.db
    .query("payments")
    .withIndex("by_sponsor_reference_month", (q) =>
      q.eq("sponsorId", sponsor._id).eq("referenceMonth", referenceMonth),
    )
    .first();

  const now = Date.now();
  if (!payment) {
    const dueDate = buildMonthlyDueDate(referenceMonth, sponsor.dueDay);
    const paymentId = await ctx.db.insert("payments", {
      ctId: args.ctId,
      sponsorId: sponsor._id,
      referenceMonth,
      type: "sponsor",
      expectedAmount: plan.amount,
      paidAmount: 0,
      dueDate,
      status: "pending",
      notes: "Portal apoiador - mensalidade",
      createdAt: now,
      updatedAt: now,
    });
    payment = (await ctx.db.get(paymentId))!;
  }

  const displayStatus = getPaymentDisplayStatus(payment);
  if (displayStatus === "paid") {
    throw new Error("Mensalidade já está paga.");
  }

  const ct = await ctx.db.get(args.ctId);
  const staticPix = resolveStaticPix(plan, ct, payment.expectedAmount, {
    notConfiguredMessage: "Pix ainda não configurado para esta academia",
  });

  return {
    paymentId: payment._id,
    amount: payment.expectedAmount,
    sponsor,
    ...staticPix,
  };
}

export const prepareMonthlyPix = internalMutation({
  args: {
    ctId: v.id("cts"),
    sponsorId: v.id("sponsors"),
  },
  handler: async (ctx, args) => prepareMonthlyPixForSupporter(ctx, args),
});

export const initSupporterMonthlyPix = mutation({
  args: {
    ctId: v.id("cts"),
    sponsorId: v.id("sponsors"),
    email: v.string(),
  },
  returns: v.object({
    paymentId: v.id("payments"),
    amount: v.number(),
    pixQrCode: v.optional(v.string()),
    pixKey: v.optional(v.string()),
    pixRecipientName: v.optional(v.string()),
    pixRecipientCpf: v.optional(v.string()),
    pixBank: v.optional(v.string()),
    pixIdentifier: v.optional(v.string()),
    pixError: v.optional(v.string()),
    hasStaticPix: v.boolean(),
  }),
  handler: async (ctx, args) => {
    const sponsor = await ctx.db.get(args.sponsorId);
    if (!sponsor || sponsor.ctId !== args.ctId) {
      throw new Error("Apoiador não encontrado.");
    }
    const normalizedEmail = args.email.trim().toLowerCase();
    if (sponsor.email?.trim().toLowerCase() !== normalizedEmail) {
      throw new Error("E-mail não confere com o cadastro do apoiador.");
    }
    const prepared = await prepareMonthlyPixForSupporter(ctx, args);
    return {
      paymentId: prepared.paymentId,
      amount: prepared.amount,
      pixQrCode: prepared.pixQrCode,
      pixKey: prepared.pixKey,
      pixRecipientName: prepared.pixRecipientName,
      pixRecipientCpf: prepared.pixRecipientCpf,
      pixBank: prepared.pixBank,
      pixIdentifier: prepared.pixIdentifier,
      pixError: prepared.pixError,
      hasStaticPix: prepared.hasStaticPix,
    };
  },
});
