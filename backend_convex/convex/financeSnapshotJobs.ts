import { v } from "convex/values";
import { internalMutation } from "./_generated/server";
import { refreshCtFinanceSnapshot } from "./lib/financeSnapshots";

export const refreshSnapshot = internalMutation({
  args: {
    ctId: v.id("cts"),
    referenceMonth: v.optional(v.string()),
  },
  returns: v.null(),
  handler: async (ctx, args) => {
    await refreshCtFinanceSnapshot(ctx, args.ctId, args.referenceMonth);
    return null;
  },
});

/** Reconcilia snapshots do mês corrente para todos os CTs (cron diário). */
export const reconcileAllSnapshots = internalMutation({
  args: {},
  returns: v.number(),
  handler: async (ctx) => {
    const cts = await ctx.db.query("cts").collect();
    for (const ct of cts) {
      await refreshCtFinanceSnapshot(ctx, ct._id);
    }
    return cts.length;
  },
});
