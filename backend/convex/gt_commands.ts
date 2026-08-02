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
    token: v.string(),
    trackerId: v.optional(v.id("gt_trackers")),
    limit: v.optional(v.number()),
  },
  handler: async (ctx, args) => {
    await assertSession(ctx, args.token);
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
    token: v.string(),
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
    payload: v.optional(v.string()),
    notes: v.optional(v.string()),
  },
  handler: async (ctx, args) => {
    const session = await assertSession(ctx, args.token);
    const { token, ...data } = args;
    return await ctx.db.insert("gt_commands", {
      ...data,
      sentByUserId: session.userId,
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
