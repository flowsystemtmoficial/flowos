import { v } from "convex/values";
import { mutation, query, internalMutation, action, internalQuery } from "./_generated/server";
import { getAuthCTId } from "./utils";
import { internal } from "./_generated/api";
import { Id } from "./_generated/dataModel";
import { mapPlanForPublicEnrollment } from "./lib/planEnrollmentLimits";
import { pickStaticPixFromCt } from "./lib/staticPix";

/** Planos diários são vendidos no portal avulso, não na matrícula mensal. */
function isEnrollmentPlan(plan: { type?: "monthly" | "daily" }) {
  return plan.type !== "daily";
}

/** Pix não é mais persistido em planos — configurado em Financeiro → Banco (CT). */
function resolvePlanPixFields() {
  return {
    pixCopiaECola: undefined,
    pixKey: undefined,
    pixRecipientName: undefined,
    pixRecipientCpf: undefined,
    pixBank: undefined,
    pixIdentifier: undefined,
  };
}

/** Action principal para criação de planos. */
export const createPlan = action({
  args: {
    token: v.string(),
    name: v.string(),
    description: v.optional(v.string()),
    amount: v.number(),
    type: v.union(v.literal("monthly"), v.literal("daily")),
    maxModalities: v.optional(v.number()),
    maxCategories: v.optional(v.number()),
    allowsDefaultCatchAll: v.optional(v.boolean()),
  },
  handler: async (ctx, args): Promise<Id<"plans">> => {
    const ctId = (await ctx.runQuery(internal.cts.getInternalCTByToken, {
      token: args.token,
    })) as Id<"cts"> | null;
    if (!ctId) throw new Error("CT não encontrado ou usuário não autorizado");

    try {
      const planId = (await ctx.runMutation(internal.plans.createInternalPlan, {
        ctId,
        name: args.name,
        description: args.description,
        amount: args.amount,
        type: args.type,
        maxModalities: args.maxModalities,
        maxCategories: args.maxCategories,
        allowsDefaultCatchAll: args.allowsDefaultCatchAll,
      })) as Id<"plans">;

      return planId;
    } catch (error: any) {
      throw new Error(`Erro ao criar plano: ${error.message}`);
    }
  },
});

export const createInternalPlan = internalMutation({
  args: {
    ctId: v.id("cts"),
    name: v.string(),
    description: v.optional(v.string()),
    amount: v.number(),
    type: v.union(v.literal("monthly"), v.literal("daily")),
    stripeProductId: v.optional(v.string()),
    stripePriceId: v.optional(v.string()),
    order: v.optional(v.number()),
    maxModalities: v.optional(v.number()),
    maxCategories: v.optional(v.number()),
    allowsDefaultCatchAll: v.optional(v.boolean()),
  },
  handler: async (ctx, args) => {
    const existing = await ctx.db
      .query("plans")
      .withIndex("by_ct_active", (q) => q.eq("ctId", args.ctId).eq("active", true))
      .filter((q) => q.eq(q.field("name"), args.name))
      .first();

    if (existing) throw new Error("Já existe um plano com este nome.");

    const pixFields = resolvePlanPixFields();

    const planId = await ctx.db.insert("plans", {
      ctId: args.ctId,
      name: args.name,
      description: args.description,
      amount: args.amount,
      type: args.type || "monthly",
      active: true,
      stripeProductId: args.stripeProductId,
      stripePriceId: args.stripePriceId,
      order: args.order || 0,
      maxModalities: args.maxModalities,
      maxCategories: args.maxCategories,
      allowsDefaultCatchAll: args.allowsDefaultCatchAll,
      ...pixFields,
      createdAt: Date.now(),
    });
    return planId;
  },
});

export const updateInternalPlan = mutation({
  args: {
    token: v.string(),
    id: v.id("plans"),
    name: v.optional(v.string()),
    description: v.optional(v.string()),
    amount: v.optional(v.number()),
    type: v.optional(v.union(v.literal("monthly"), v.literal("daily"))),
    active: v.optional(v.boolean()),
    order: v.optional(v.number()),
  },
  handler: async (ctx, args) => {
    const ctId = await getAuthCTId(ctx, args.token);
    const plan = await ctx.db.get(args.id);
    if (!plan || plan.ctId !== ctId) throw new Error("Plano não encontrado.");

    const { token, id, ...updateFields } = args;
    await ctx.db.patch(id, updateFields);
  },
});

export const updatePlansOrder = mutation({
  args: {
    token: v.string(),
    orders: v.array(
      v.object({
        id: v.id("plans"),
        order: v.number(),
      }),
    ),
  },
  handler: async (ctx, args) => {
    const ctId = await getAuthCTId(ctx, args.token);

    for (const item of args.orders) {
      const plan = await ctx.db.get(item.id);
      if (plan && plan.ctId === ctId) {
        await ctx.db.patch(item.id, { order: item.order });
      }
    }
  },
});

export const getPlans = query({
  args: {
    token: v.string(),
    type: v.optional(v.union(v.literal("monthly"), v.literal("daily"))),
  },
  handler: async (ctx, args) => {
    const ctId = await getAuthCTId(ctx, args.token);
    let q = ctx.db
      .query("plans")
      .withIndex("by_ct_active", (q) => q.eq("ctId", ctId).eq("active", true));

    if (args.type) {
      q = q.filter((q) => q.eq(q.field("type"), args.type));
    }

    const plans = await q.collect();
    return plans.sort((a, b) => (a.order ?? 0) - (b.order ?? 0));
  },
});

export const getPlan = query({
  args: {
    token: v.string(),
    id: v.id("plans"),
  },
  handler: async (ctx, args) => {
    const ctId = await getAuthCTId(ctx, args.token);
    const plan = await ctx.db.get(args.id);
    if (!plan || plan.ctId !== ctId || !plan.active) return null;
    return plan;
  },
});

export const getPlansPublic = query({
  args: {
    ctId: v.id("cts"),
    type: v.optional(v.union(v.literal("monthly"), v.literal("daily"))),
  },
  handler: async (ctx, args) => {
    let q = ctx.db
      .query("plans")
      .withIndex("by_ct_active", (q) => q.eq("ctId", args.ctId).eq("active", true));

    if (args.type) {
      q = q.filter((q) => q.eq(q.field("type"), args.type));
    }

    const plans = await q.collect();
    return plans.sort((a, b) => (a.order ?? 0) - (b.order ?? 0));
  },
});

/** Planos ativos apenas com convite pendente válido (cadastro público por link). */
export const getPlansByInviteToken = query({
  args: { inviteToken: v.string() },
  handler: async (ctx, args) => {
    // 1. Tentar convite individual
    const invite = await ctx.db
      .query("studentInvites")
      .withIndex("by_token", (q) => q.eq("token", args.inviteToken))
      .unique();

    if (invite) {
      if (invite.status !== "pending" || invite.expiresAt < Date.now()) {
        return [];
      }
      const ct = await ctx.db.get(invite.ctId);
      const ctPix = pickStaticPixFromCt(ct);
      const plans = await ctx.db
        .query("plans")
        .withIndex("by_ct_active", (q) => q.eq("ctId", invite.ctId).eq("active", true))
        .collect();
      return plans
        .filter(isEnrollmentPlan)
        .sort((a, b) => (a.order ?? 0) - (b.order ?? 0))
        .map((plan) => mapPlanForPublicEnrollment(plan, ctPix));
    }

    // 2. Tentar convite público da academia
    const ct = await ctx.db
      .query("cts")
      .withIndex("by_public_invite_token", (q) => q.eq("publicInviteToken", args.inviteToken))
      .unique();

    if (ct) {
      const ctPix = pickStaticPixFromCt(ct);
      const plans = await ctx.db
        .query("plans")
        .withIndex("by_ct_active", (q) => q.eq("ctId", ct._id).eq("active", true))
        .collect();
      return plans
        .filter(isEnrollmentPlan)
        .sort((a, b) => (a.order ?? 0) - (b.order ?? 0))
        .map((plan) => mapPlanForPublicEnrollment(plan, ctPix));
    }

    return [];
  },
});

export const updatePlan = mutation({
  args: {
    token: v.string(),
    id: v.id("plans"),
    name: v.optional(v.string()),
    description: v.optional(v.string()),
    amount: v.optional(v.number()),
    type: v.optional(v.union(v.literal("monthly"), v.literal("daily"))),
    active: v.optional(v.boolean()),
    maxModalities: v.optional(v.number()),
    maxCategories: v.optional(v.number()),
    allowsDefaultCatchAll: v.optional(v.boolean()),
  },
  handler: async (ctx, args) => {
    const ctId = await getAuthCTId(ctx, args.token);
    const { id, token, ...rest } = args;
    const existing = await ctx.db.get(id);
    if (!existing || existing.ctId !== ctId) throw new Error("Plano não encontrado");

    await ctx.db.patch(id, rest);

    // Se o valor foi alterado, sincronizar os alunos
    if (args.amount !== undefined && args.amount !== existing.amount) {
      await ctx.runMutation(internal.students.syncStudentsWithPlan, {
        planId: id,
        newAmount: args.amount,
      });
    }
  },
});

export const deletePlan = mutation({
  args: {
    token: v.string(),
    id: v.id("plans"),
  },
  handler: async (ctx, args) => {
    const ctId = await getAuthCTId(ctx, args.token);
    const existing = await ctx.db.get(args.id);
    if (!existing || existing.ctId !== ctId) throw new Error("Plano não encontrado");

    await ctx.db.patch(args.id, { active: false });
  },
});

export const listPublic = query({
  args: { ctId: v.id("cts") },
  handler: async (ctx, args) => {
    const plans = await ctx.db
      .query("plans")
      .withIndex("by_ct_active", (q) => q.eq("ctId", args.ctId).eq("active", true))
      .collect();

    return plans.sort((a, b) => (a.order ?? 0) - (b.order ?? 0));
  },
});

export const getInternalByPriceId = internalQuery({
  args: { stripePriceId: v.string() },
  handler: async (ctx, args) => {
    const plan = await ctx.db
      .query("plans")
      .withIndex("by_stripe_price", (q) => q.eq("stripePriceId", args.stripePriceId))
      .first();
    if (!plan) return null;
    const ct = await ctx.db.get(plan.ctId);
    return { plan, ct };
  },
});

export const getActivePlansByDomain = query({
  args: {
    subdomain: v.string(),
    isCustom: v.optional(v.boolean()),
  },
  handler: async (ctx, args) => {
    const normalizedSubdomain = args.subdomain.toLowerCase().trim();

    let ct;
    if (args.isCustom) {
      ct = await ctx.db
        .query("cts")
        .withIndex("by_custom_domain", (q) => q.eq("customDomain", normalizedSubdomain))
        .unique();
    } else {
      ct = await ctx.db
        .query("cts")
        .withIndex("by_subdomain", (q) => q.eq("subdomain", normalizedSubdomain))
        .unique();
    }

    if (!ct) return [];

    const plans = await ctx.db
      .query("plans")
      .withIndex("by_ct_active", (q) => q.eq("ctId", ct._id).eq("active", true))
      .collect();

    const ctPix = pickStaticPixFromCt(ct);
    const sortedPlans = plans
      .filter(isEnrollmentPlan)
      .sort((a, b) => (a.order ?? 0) - (b.order ?? 0));

    return sortedPlans.map((plan) => mapPlanForPublicEnrollment(plan, ctPix));
  },
});
