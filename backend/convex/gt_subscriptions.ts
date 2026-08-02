import { v } from "convex/values";
import { mutation, query } from "./_generated/server";
import { Id } from "./_generated/dataModel";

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
    const subs = await ctx.db.query("gt_subscriptions").order("desc").collect();
    const enriched = await Promise.all(
      subs.map(async (s: any) => {
        const vehicle = s.vehicleId ? await ctx.db.get(s.vehicleId as Id<"gt_vehicles">) : null;
        const user = s.userId ? await ctx.db.get(s.userId as Id<"users">) : null;
        return {
          ...s,
          vehicle,
          user: user ? { _id: user._id, name: user.name, email: user.email } : null,
        };
      })
    );
    return enriched;
  },
});

export const create = mutation({
  args: {
    token: v.string(),
    vehicleId: v.optional(v.id("gt_vehicles")),
    clientId: v.optional(v.id("gt_clients")),
    userId: v.optional(v.id("users")),
    plan: v.string(),
    priceMonthly: v.number(),
    setupFee: v.optional(v.number()),
    startsAt: v.number(),
    expiresAt: v.number(),
    notes: v.optional(v.string()),
  },
  handler: async (ctx, args) => {
    await assertSession(ctx, args.token);
    const { token, ...data } = args;
    return await ctx.db.insert("gt_subscriptions", {
      ...data,
      status: "active",
      createdAt: Date.now(),
      updatedAt: Date.now(),
    });
  },
});

export const update = mutation({
  args: {
    token: v.string(),
    id: v.id("gt_subscriptions"),
    plan: v.optional(v.string()),
    status: v.optional(
      v.union(
        v.literal("active"),
        v.literal("suspended"),
        v.literal("cancelled"),
        v.literal("expired")
      )
    ),
    priceMonthly: v.optional(v.number()),
    setupFee: v.optional(v.number()),
    expiresAt: v.optional(v.number()),
    clientId: v.optional(v.id("gt_clients")),
    vehicleId: v.optional(v.id("gt_vehicles")),
    notes: v.optional(v.string()),
  },
  handler: async (ctx, args) => {
    await assertSession(ctx, args.token);
    const { token, id, ...updates } = args;
    await ctx.db.patch(id, { ...updates, updatedAt: Date.now() });
  },
});

export const remove = mutation({
  args: { token: v.string(), id: v.id("gt_subscriptions") },
  handler: async (ctx, args) => {
    await assertSession(ctx, args.token);
    await ctx.db.delete(args.id);
  },
});
