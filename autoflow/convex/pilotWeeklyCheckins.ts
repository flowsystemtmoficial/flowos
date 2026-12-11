import { v } from "convex/values";
import { mutation } from "./_generated/server";
import { assertAdminAccess } from "./utils";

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
