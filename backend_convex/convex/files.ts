import { v } from "convex/values";
import { query } from "./_generated/server";

export const getUrl = query({
  args: { storageId: v.string() },
  handler: async (ctx, args) => {
    try {
      return await ctx.storage.getUrl(args.storageId);
    } catch (e) {
      return null;
    }
  },
});
