import { v } from "convex/values";
import { query } from "./_generated/server";
import { assertPlatformAdminAccess } from "./utils";

export const getPlatformSettings = query({
  args: { adminPassword: v.string() },
  returns: v.object({
    domain_monthly_price: v.number(),
  }),
  handler: async (ctx, args) => {
    await assertPlatformAdminAccess(ctx, args.adminPassword);

    const settings = await ctx.db.query("platformSettings").first();
    return {
      domain_monthly_price: settings?.domain_monthly_price ?? 30,
    };
  },
});
