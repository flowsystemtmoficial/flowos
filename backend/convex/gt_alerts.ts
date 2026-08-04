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
  args: {
    vehicleId: v.optional(v.id("gt_vehicles")),
    acknowledged: v.optional(v.boolean()),
    limit: v.optional(v.number()),
  },
  handler: async (ctx, args) => {
    const identity = await ctx.auth.getUserIdentity();
    if (!identity) throw new Error("Unauthorized");

    let alerts = await ctx.db.query("gt_alerts").order("desc").collect();
    if (args.vehicleId !== undefined) {
      alerts = alerts.filter((a: any) => a.vehicleId === args.vehicleId);
    }
    if (args.acknowledged !== undefined) {
      alerts = alerts.filter((a: any) => a.acknowledged === args.acknowledged);
    }
    const limit = args.limit ?? 50;
    const enriched = await Promise.all(
      alerts.slice(0, limit).map(async (alert: any) => {
        const vehicle = alert.vehicleId ? await ctx.db.get(alert.vehicleId) : null;
        const tracker = alert.trackerId ? await ctx.db.get(alert.trackerId) : null;
        return { ...alert, vehicle, tracker };
      })
    );
    return enriched;
  },
});

export const create = mutation({
  args: {
    vehicleId: v.optional(v.id("gt_vehicles")),
    trackerId: v.optional(v.id("gt_trackers")),
    alertType: v.union(
      v.literal("speed_exceeded"),
      v.literal("geofence_exit"),
      v.literal("geofence_enter"),
      v.literal("low_battery"),
      v.literal("signal_lost"),
      v.literal("panic"),
      v.literal("engine_blocked"),
      v.literal("engine_unblocked"),
      v.literal("ignition_on"),
      v.literal("ignition_off")
    ),
    severity: v.union(v.literal("critical"), v.literal("warning"), v.literal("info")),
    message: v.string(),
    latitude: v.optional(v.number()),
    longitude: v.optional(v.number()),
    speed: v.optional(v.number()),
  },
  handler: async (ctx, args) => {
    return await ctx.db.insert("gt_alerts", {
      ...args,
      acknowledged: false,
      acknowledgedAt: undefined,
      acknowledgedByUserId: undefined,
      createdAt: Date.now(),
    });
  },
});

export const acknowledge = mutation({
  args: { id: v.id("gt_alerts") },
  handler: async (ctx, args) => {
    const identity = await ctx.auth.getUserIdentity();
    if (!identity) throw new Error("Unauthorized");

    const user = await ctx.db
      .query("users")
      .withIndex("by_token", (q) => q.eq("tokenIdentifier", identity.tokenIdentifier))
      .unique();

    await ctx.db.patch(args.id, {
      acknowledged: true,
      acknowledgedAt: Date.now(),
      acknowledgedByUserId: user?._id,
    });
  },
});

export const acknowledgeAll = mutation({
  args: {},
  handler: async (ctx) => {
    const identity = await ctx.auth.getUserIdentity();
    if (!identity) throw new Error("Unauthorized");

    const user = await ctx.db
      .query("users")
      .withIndex("by_token", (q) => q.eq("tokenIdentifier", identity.tokenIdentifier))
      .unique();

    const pending = await ctx.db
      .query("gt_alerts")
      .withIndex("by_acknowledged", (q: any) => q.eq("acknowledged", false))
      .collect();
    await Promise.all(
      pending.map((a: any) =>
        ctx.db.patch(a._id, {
          acknowledged: true,
          acknowledgedAt: Date.now(),
          acknowledgedByUserId: user?._id,
        })
      )
    );
  },
});
