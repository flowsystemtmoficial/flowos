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
    const vehicles = await ctx.db.query("gt_vehicles").order("desc").collect();
    const enriched = await Promise.all(
      vehicles.map(async (v: any) => {
        const client = v.clientId ? await ctx.db.get(v.clientId) : null;
        return { ...v, client };
      })
    );
    return enriched;
  },
});

export const get = query({
  args: { token: v.string(), id: v.id("gt_vehicles") },
  handler: async (ctx, args) => {
    await assertSession(ctx, args.token);
    const vehicle = await ctx.db.get(args.id);
    if (!vehicle) return null;
    const client = vehicle.clientId ? await ctx.db.get(vehicle.clientId) : null;
    return { ...vehicle, client };
  },
});

export const getStats = query({
  args: { token: v.string() },
  handler: async (ctx, args) => {
    await assertSession(ctx, args.token);
    const vehicles = await ctx.db.query("gt_vehicles").collect();
    const trackers = await ctx.db.query("gt_trackers").collect();
    const alerts = await ctx.db
      .query("gt_alerts")
      .withIndex("by_acknowledged", (q: any) => q.eq("acknowledged", false))
      .collect();
    const subscriptions = await ctx.db.query("gt_subscriptions").collect();
    return {
      totalVehicles: vehicles.length,
      activeVehicles: vehicles.filter((v: any) => v.status === "active").length,
      onlineTrackers: trackers.filter((t: any) => t.status === "online").length,
      offlineTrackers: trackers.filter((t: any) => t.status === "offline").length,
      totalTrackers: trackers.length,
      pendingAlerts: alerts.length,
      criticalAlerts: alerts.filter((a: any) => a.severity === "critical").length,
      activeSubscriptions: subscriptions.filter((s: any) => s.status === "active").length,
      totalSubscriptions: subscriptions.length,
    };
  },
});

export const create = mutation({
  args: {
    token: v.string(),
    plate: v.string(),
    brand: v.string(),
    model: v.string(),
    year: v.number(),
    color: v.optional(v.string()),
    chassisNumber: v.optional(v.string()),
    engineNumber: v.optional(v.string()),
    vehicleType: v.union(v.literal("motorcycle"), v.literal("car"), v.literal("truck")),
    clientId: v.optional(v.id("gt_clients")),
    imei: v.optional(v.string()),
    simCard: v.optional(v.string()),
    simOperator: v.optional(v.string()),
    notes: v.optional(v.string()),
    ownerName: v.optional(v.string()),
    ownerPhone: v.optional(v.string()),
    ownerDocument: v.optional(v.string()),
  },
  handler: async (ctx, args) => {
    await assertSession(ctx, args.token);
    
    let resolvedClientId = args.clientId;

    // If owner document is provided, find or create the client
    if (args.ownerDocument && args.ownerDocument.trim()) {
      const doc = args.ownerDocument.trim();
      const existingClient = await ctx.db
        .query("gt_clients")
        .withIndex("by_document", (q: any) => q.eq("document", doc))
        .first();

      if (existingClient) {
        resolvedClientId = existingClient._id;
      } else {
        // Create new client
        resolvedClientId = await ctx.db.insert("gt_clients", {
          name: args.ownerName ?? "Proprietário",
          document: doc,
          email: "cliente_vazio@fightflow.com.br", // Temporary fallback email
          phone: args.ownerPhone ?? "",
          status: "active",
          createdAt: Date.now(),
          updatedAt: Date.now(),
        });
      }
    }

    const { token, ownerName, ownerPhone, ownerDocument, clientId, ...vehicleData } = args;

    return await ctx.db.insert("gt_vehicles", {
      ...vehicleData,
      clientId: resolvedClientId,
      status: "active",
      trackingStatus: "offline",
      createdAt: Date.now(),
      updatedAt: Date.now(),
    });
  },
});

export const update = mutation({
  args: {
    token: v.string(),
    id: v.id("gt_vehicles"),
    plate: v.optional(v.string()),
    brand: v.optional(v.string()),
    model: v.optional(v.string()),
    year: v.optional(v.number()),
    color: v.optional(v.string()),
    chassisNumber: v.optional(v.string()),
    engineNumber: v.optional(v.string()),
    vehicleType: v.optional(
      v.union(v.literal("motorcycle"), v.literal("car"), v.literal("truck"))
    ),
    clientId: v.optional(v.id("gt_clients")),
    imei: v.optional(v.string()),
    simCard: v.optional(v.string()),
    simOperator: v.optional(v.string()),
    status: v.optional(v.union(v.literal("active"), v.literal("inactive"))),
    notes: v.optional(v.string()),
  },
  handler: async (ctx, args) => {
    await assertSession(ctx, args.token);
    const { token, id, ...updates } = args;
    await ctx.db.patch(id, { ...updates, updatedAt: Date.now() });
  },
});

export const remove = mutation({
  args: { token: v.string(), id: v.id("gt_vehicles") },
  handler: async (ctx, args) => {
    await assertSession(ctx, args.token);
    await ctx.db.delete(args.id);
  },
});
