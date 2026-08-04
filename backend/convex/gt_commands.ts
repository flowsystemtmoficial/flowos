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
  args: {
    trackerId: v.optional(v.id("gt_trackers")),
    limit: v.optional(v.number()),
  },
  handler: async (ctx, args) => {
    const identity = await ctx.auth.getUserIdentity();
    if (!identity) throw new Error("Unauthorized");

    let commands = await ctx.db.query("gt_commands").order("desc").collect();
    if (args.trackerId) {
      commands = commands.filter((c: any) => c.trackerId === args.trackerId);
    }
    const limit = args.limit ?? 100;
    const enriched = await Promise.all(
      commands.slice(0, limit).map(async (cmd: any) => {
        const tracker = await ctx.db.get(cmd.trackerId as Id<"gt_trackers">);
        const vehicle = tracker?.vehicleId ? await ctx.db.get(tracker.vehicleId as Id<"gt_vehicles">) : null;
        const sentByUser = cmd.sentByUserId ? await ctx.db.get(cmd.sentByUserId as Id<"users">) : null;
        return {
          ...cmd,
          tracker,
          vehicle,
          sentByUser: sentByUser
            ? { _id: sentByUser._id, name: sentByUser.name, email: sentByUser.email }
            : null,
        };
      })
    );
    return enriched;
  },
});

export const send = mutation({
  args: {
    trackerId: v.id("gt_trackers"),
    commandType: v.union(
      v.literal("block_engine"),
      v.literal("unblock_engine"),
      v.literal("request_location"),
      v.literal("reset_device"),
      v.literal("set_interval"),
      v.literal("get_info"),
      v.literal("custom")
    ),
    payload: v.optional(v.union(v.string(), v.null())),
    notes: v.optional(v.string()),
  },
  handler: async (ctx, args) => {
    const identity = await ctx.auth.getUserIdentity();
    if (!identity) throw new Error("Unauthorized");

    // Buscar o usuário no banco para pegar o ID real dele
    const user = await ctx.db
      .query("users")
      .withIndex("by_token", (q) => q.eq("tokenIdentifier", identity.tokenIdentifier))
      .unique();

    if (!user) throw new Error("Usuário não encontrado no banco de dados.");

    // Remove campos nulos para evitar erro no insert da tabela que usa v.optional
    const { payload, notes, ...rest } = args;
    const cleanData: any = { ...rest };
    if (payload !== null && payload !== undefined) cleanData.payload = payload;
    if (notes !== null && notes !== undefined) cleanData.notes = notes;

    return await ctx.db.insert("gt_commands", {
      ...cleanData,
      sentByUserId: user._id,
      status: "pending",
      sentAt: Date.now(),
      confirmedAt: undefined,
      errorMessage: undefined,
      createdAt: Date.now(),
    });
  },
});

export const updateStatus = mutation({
  args: {
    id: v.id("gt_commands"),
    status: v.union(v.literal("pending"), v.literal("confirmed"), v.literal("failed")),
    errorMessage: v.optional(v.string()),
  },
  handler: async (ctx, args) => {
    const { id, status, errorMessage } = args;
    await ctx.db.patch(id, {
      status,
      errorMessage: errorMessage ?? undefined,
      confirmedAt: status === "confirmed" ? Date.now() : undefined,
    });
  },
});

export const getPendingByImei = query({
  args: { imei: v.string() },
  handler: async (ctx, args) => {
    // Busca o rastreador pelo IMEI
    const tracker = await ctx.db
      .query("gt_trackers")
      .withIndex("by_imei", (q) => q.eq("imei", args.imei))
      .unique();

    if (!tracker) return [];

    // Busca comandos pendentes para este rastreador
    return await ctx.db
      .query("gt_commands")
      .withIndex("by_tracker", (q) => q.eq("trackerId", tracker._id))
      .filter((q) => q.eq(q.field("status"), "pending"))
      .collect();
  },
});
