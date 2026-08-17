import { v } from "convex/values";
import { mutation, query, internalQuery } from "./_generated/server";
import { assertPlatformAdminAccess } from "./utils";

export const getPlatformSettings = query({
  args: { adminPassword: v.string() },
  handler: async (ctx, args) => {
    await assertPlatformAdminAccess(ctx, args.adminPassword);

    const settings = await ctx.db.query("platformSettings").first();
    return {
      domain_monthly_price: settings?.domain_monthly_price ?? 39,
    };
  },
});

export const getInternalPlatformSettings = internalQuery({
  args: {},
  handler: async (ctx) => {
    return await ctx.db.query("platformSettings").first();
  },
});

export const updatePlatformSettings = mutation({
  args: {
    adminPassword: v.string(),
    domain_monthly_price: v.optional(v.number()),
  },
  handler: async (ctx, args) => {
    await assertPlatformAdminAccess(ctx, args.adminPassword);

    const { adminPassword, ...settingsData } = args;
    const existing = await ctx.db.query("platformSettings").first();

    if (existing) {
      await ctx.db.patch(existing._id, {
        ...settingsData,
        updatedAt: Date.now(),
      });
    } else {
      await ctx.db.insert("platformSettings", {
        domain_monthly_price: args.domain_monthly_price ?? 39,
        updatedAt: Date.now(),
      });
    }

    return { success: true };
  },
});

export const getPublicSettings = query({
  args: {},
  handler: async (ctx) => {
    const settings = await ctx.db.query("platformSettings").first();
    return {
      domain_monthly_price: settings?.domain_monthly_price ?? 39,
    };
  },
});
