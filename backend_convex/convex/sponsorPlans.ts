import { v } from "convex/values";
import { mutation, query } from "./_generated/server";
import { getAuthAdminCTId } from "./utils";

export const list = query({
  args: { token: v.string() },
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTId(ctx, args.token);
    const plans = await ctx.db
      .query("sponsorPlans")
      .withIndex("by_ct", (q) => q.eq("ctId", ctId))
      .collect();
    return plans.sort((a, b) => (a.order ?? 0) - (b.order ?? 0));
  },
});

export const listPublicByCt = query({
  args: { ctId: v.id("cts") },
  handler: async (ctx, args) => {
    const plans = await ctx.db
      .query("sponsorPlans")
      .withIndex("by_ct_active", (q) => q.eq("ctId", args.ctId).eq("active", true))
      .collect();
    return plans.sort((a, b) => (a.order ?? 0) - (b.order ?? 0));
  },
});

export const create = mutation({
  args: {
    token: v.string(),
    name: v.string(),
    description: v.optional(v.string()),
    amount: v.number(),
    benefits: v.optional(v.array(v.string())),
  },
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTId(ctx, args.token);
    const existing = await ctx.db
      .query("sponsorPlans")
      .withIndex("by_ct", (q) => q.eq("ctId", ctId))
      .filter((q) => q.and(q.eq(q.field("name"), args.name), q.eq(q.field("active"), true)))
      .first();
    if (existing) throw new Error("Já existe um plano de apoio com este nome.");

    const all = await ctx.db
      .query("sponsorPlans")
      .withIndex("by_ct", (q) => q.eq("ctId", ctId))
      .collect();

    return await ctx.db.insert("sponsorPlans", {
      ctId,
      name: args.name,
      description: args.description,
      amount: args.amount,
      active: true,
      benefits: args.benefits,
      order: all.length,
      createdAt: Date.now(),
    });
  },
});

export const update = mutation({
  args: {
    token: v.string(),
    id: v.id("sponsorPlans"),
    name: v.optional(v.string()),
    description: v.optional(v.string()),
    amount: v.optional(v.number()),
    active: v.optional(v.boolean()),
    benefits: v.optional(v.array(v.string())),
    order: v.optional(v.number()),
  },
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTId(ctx, args.token);
    const plan = await ctx.db.get(args.id);
    if (!plan || plan.ctId !== ctId) throw new Error("Plano não encontrado.");

    const { token, id, ...fields } = args;
    await ctx.db.patch(id, fields);
  },
});

export const remove = mutation({
  args: { token: v.string(), id: v.id("sponsorPlans") },
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTId(ctx, args.token);
    const plan = await ctx.db.get(args.id);
    if (!plan || plan.ctId !== ctId) throw new Error("Plano não encontrado.");

    const linked = await ctx.db
      .query("sponsors")
      .withIndex("by_ct", (q) => q.eq("ctId", ctId))
      .filter((q) => q.eq(q.field("planId"), args.id))
      .first();
    if (linked) {
      throw new Error("Este plano possui apoiadores vinculados. Desative-o em vez de excluir.");
    }

    await ctx.db.delete(args.id);
  },
});

export const reorder = mutation({
  args: {
    token: v.string(),
    orders: v.array(v.object({ id: v.id("sponsorPlans"), order: v.number() })),
  },
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTId(ctx, args.token);
    for (const item of args.orders) {
      const plan = await ctx.db.get(item.id);
      if (!plan || plan.ctId !== ctId) continue;
      await ctx.db.patch(item.id, { order: item.order });
    }
  },
});
