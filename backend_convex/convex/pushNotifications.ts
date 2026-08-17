import { v } from "convex/values";
import { internalMutation, internalQuery, mutation } from "./_generated/server";
import { internal } from "./_generated/api";
import { getUserId } from "./utils";
import type { Id } from "./_generated/dataModel";

const platformValidator = v.union(v.literal("android"), v.literal("ios"));

export const registerDeviceToken = mutation({
  args: {
    token: v.string(),
    deviceToken: v.string(),
    platform: platformValidator,
  },
  returns: v.null(),
  handler: async (ctx, args) => {
    const user = await getUserId(ctx, args.token);

    const trimmedToken = args.deviceToken.trim();
    if (!trimmedToken) {
      throw new Error("Token de dispositivo inválido.");
    }

    const now = Date.now();
    const existing = await ctx.db
      .query("pushDeviceTokens")
      .withIndex("by_token", (q) => q.eq("token", trimmedToken))
      .unique();

    if (existing) {
      if (existing.userId !== user._id) {
        await ctx.db.patch(existing._id, {
          userId: user._id,
          platform: args.platform,
          updatedAt: now,
        });
      } else {
        await ctx.db.patch(existing._id, {
          platform: args.platform,
          updatedAt: now,
        });
      }
      return null;
    }

    await ctx.db.insert("pushDeviceTokens", {
      userId: user._id,
      token: trimmedToken,
      platform: args.platform,
      createdAt: now,
      updatedAt: now,
    });

    return null;
  },
});

export const unregisterDeviceToken = mutation({
  args: {
    token: v.string(),
    deviceToken: v.string(),
  },
  returns: v.null(),
  handler: async (ctx, args) => {
    const user = await getUserId(ctx, args.token);
    const trimmedToken = args.deviceToken.trim();
    if (!trimmedToken) return null;

    const existing = await ctx.db
      .query("pushDeviceTokens")
      .withIndex("by_token", (q) => q.eq("token", trimmedToken))
      .unique();

    if (existing && existing.userId === user._id) {
      await ctx.db.delete(existing._id);
    }

    return null;
  },
});

export const getTokensForUsers = internalQuery({
  args: {
    userIds: v.array(v.id("users")),
  },
  returns: v.array(
    v.object({
      _id: v.id("pushDeviceTokens"),
      userId: v.id("users"),
      token: v.string(),
      platform: platformValidator,
    }),
  ),
  handler: async (ctx, args) => {
    const targetIds = new Set(args.userIds);
    const results: Array<{
      _id: Id<"pushDeviceTokens">;
      userId: Id<"users">;
      token: string;
      platform: "android" | "ios";
    }> = [];

    for (const userId of targetIds) {
      const userTokens = await ctx.db
        .query("pushDeviceTokens")
        .withIndex("by_user", (q) => q.eq("userId", userId))
        .collect();

      for (const row of userTokens) {
        results.push({
          _id: row._id,
          userId: row.userId,
          token: row.token,
          platform: row.platform,
        });
      }
    }

    return results;
  },
});

export const removeDeviceTokens = internalMutation({
  args: {
    tokenIds: v.array(v.id("pushDeviceTokens")),
  },
  returns: v.null(),
  handler: async (ctx, args) => {
    for (const tokenId of args.tokenIds) {
      const existing = await ctx.db.get(tokenId);
      if (existing) {
        await ctx.db.delete(tokenId);
      }
    }
    return null;
  },
});

export const removeDeviceTokenById = internalMutation({
  args: {
    tokenId: v.id("pushDeviceTokens"),
  },
  returns: v.null(),
  handler: async (ctx, args) => {
    const existing = await ctx.db.get(args.tokenId);
    if (existing) {
      await ctx.db.delete(args.tokenId);
    }
    return null;
  },
});

export const sendPushToUsers = internalMutation({
  args: {
    userIds: v.array(v.id("users")),
    title: v.string(),
    message: v.string(),
    link: v.optional(v.string()),
    actionId: v.optional(v.literal("approve_payment")),
    studentId: v.optional(v.id("members")),
    approvalType: v.optional(v.union(v.literal("cash"), v.literal("pending"))),
  },
  returns: v.null(),
  handler: async (ctx, args) => {
    if (args.userIds.length === 0) return null;

    await ctx.scheduler.runAfter(0, internal.pushNotificationsActions.deliverPush, {
      userIds: args.userIds,
      title: args.title,
      message: args.message,
      link: args.link,
      actionId: args.actionId,
      studentId: args.studentId,
      approvalType: args.approvalType,
    });

    return null;
  },
});
