import { v } from "convex/values";
import { mutation, query } from "./_generated/server";

async function assertSession(ctx: any, token: string) {
  const session = await ctx.db
    .query("sessions")
    .withIndex("by_token", (q: any) => q.eq("token", token))
    .unique();
  if (!session || session.expiresAt < Date.now()) throw new Error("Unauthorized");
  return session;
}

export const list = query({
  args: { token: v.string() },
  handler: async (ctx, args) => {
    await assertSession(ctx, args.token);
    return await ctx.db.query("gt_expenses").order("desc").collect();
  },
});

export const create = mutation({
  args: {
    token: v.string(),
    description: v.string(),
    amount: v.number(),
    quantity: v.optional(v.number()),
    unitPrice: v.optional(v.number()),
    isRecurring: v.optional(v.boolean()),
    recurringAmount: v.optional(v.number()),
    recurringUnitPrice: v.optional(v.number()),
    link: v.optional(v.string()),
    category: v.union(v.literal("equipment"), v.literal("sim_card"), v.literal("marketing"), v.literal("other")),
    date: v.number(),
    notes: v.optional(v.string()),
  },
  handler: async (ctx, args) => {
    await assertSession(ctx, args.token);
    const { token, ...data } = args;
    return await ctx.db.insert("gt_expenses", {
      ...data,
      createdAt: Date.now(),
      updatedAt: Date.now(),
    });
  },
});

export const remove = mutation({
  args: { token: v.string(), id: v.id("gt_expenses") },
  handler: async (ctx, args) => {
    await assertSession(ctx, args.token);
    await ctx.db.delete(args.id);
  },
});

export const update = mutation({
  args: {
    token: v.string(),
    id: v.id("gt_expenses"),
    description: v.optional(v.string()),
    amount: v.optional(v.number()),
    quantity: v.optional(v.number()),
    unitPrice: v.optional(v.number()),
    isRecurring: v.optional(v.boolean()),
    recurringAmount: v.optional(v.number()),
    recurringUnitPrice: v.optional(v.number()),
    link: v.optional(v.string()),
    category: v.optional(v.union(v.literal("equipment"), v.literal("sim_card"), v.literal("marketing"), v.literal("other"))),
    date: v.optional(v.number()),
    notes: v.optional(v.string()),
  },
  handler: async (ctx, args) => {
    await assertSession(ctx, args.token);
    const { token, id, ...updates } = args;
    await ctx.db.patch(id, {
      ...updates,
      updatedAt: Date.now(),
    });
  },
});
