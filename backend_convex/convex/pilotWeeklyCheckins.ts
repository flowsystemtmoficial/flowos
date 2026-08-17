import { v } from "convex/values";
import { mutation, query } from "./_generated/server";
import { assertAdminAccess } from "./utils";

export const listByCt = query({
  args: {
    adminPassword: v.string(),
    ctId: v.id("cts"),
    limit: v.optional(v.number()),
  },
  handler: async (ctx, args) => {
    await assertAdminAccess(ctx, args.adminPassword);
    const limit = Math.min(Math.max(args.limit ?? 50, 1), 200);
    return await ctx.db
      .query("pilotWeeklyCheckins")
      .withIndex("by_ct_date", (q) => q.eq("ctId", args.ctId))
      .order("desc")
      .take(limit);
  },
});

export const create = mutation({
  args: {
    adminPassword: v.string(),
    ctId: v.id("cts"),
    leadId: v.optional(v.id("crmLeads")),
    pilotId: v.optional(v.id("validationPilots")),
    date: v.number(),
    participants: v.optional(v.string()),
    usedThisWeek: v.optional(v.string()),
    whatWorked: v.optional(v.string()),
    whatBlocked: v.optional(v.string()),
    mostUsefulPart: v.optional(v.string()),
    doneOutsideSystem: v.optional(v.string()),
    bugsReported: v.optional(v.string()),
    featureRequests: v.optional(v.string()),
    perceivedFinancialValue: v.optional(v.string()),
    wouldContinueUsing: v.optional(v.string()),
    wouldPayAfterPilot: v.optional(v.string()),
    nextStepAgreed: v.optional(v.string()),
  },
  handler: async (ctx, args) => {
    await assertAdminAccess(ctx, args.adminPassword);
    const now = Date.now();
    const { adminPassword, ...data } = args;
    return await ctx.db.insert("pilotWeeklyCheckins", {
      ...data,
      createdAt: now,
      updatedAt: now,
    });
  },
});

export const update = mutation({
  args: {
    adminPassword: v.string(),
    id: v.id("pilotWeeklyCheckins"),
    date: v.optional(v.number()),
    participants: v.optional(v.string()),
    usedThisWeek: v.optional(v.string()),
    whatWorked: v.optional(v.string()),
    whatBlocked: v.optional(v.string()),
    mostUsefulPart: v.optional(v.string()),
    doneOutsideSystem: v.optional(v.string()),
    bugsReported: v.optional(v.string()),
    featureRequests: v.optional(v.string()),
    perceivedFinancialValue: v.optional(v.string()),
    wouldContinueUsing: v.optional(v.string()),
    wouldPayAfterPilot: v.optional(v.string()),
    nextStepAgreed: v.optional(v.string()),
  },
  handler: async (ctx, args) => {
    await assertAdminAccess(ctx, args.adminPassword);
    const { adminPassword, id, ...updates } = args;
    const existing = await ctx.db.get(id);
    if (!existing) throw new Error("Check-in não encontrado");
    await ctx.db.patch(id, {
      ...updates,
      updatedAt: Date.now(),
    });
  },
});
