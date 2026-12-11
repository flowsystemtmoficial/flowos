import { v } from "convex/values";
import { query } from "./_generated/server";
import type { Id } from "./_generated/dataModel";
import { canAccessStorage } from "./lib/storageAccess";
import {
  assertPlatformAdminAccess,
  getUserId,
} from "./utils";

export const getUrl = query({
  args: {
    token: v.string(),
    storageId: v.string(),
    adminCredential: v.optional(v.string()),
  },
  returns: v.union(v.string(), v.null()),
  handler: async (ctx, args) => {
    if (args.adminCredential) {
      try {
        await assertPlatformAdminAccess(ctx, args.adminCredential);
      } catch {
        return null;
      }
      try {
        return await ctx.storage.getUrl(args.storageId as Id<"_storage">);
      } catch {
        return null;
      }
    }

    const user = await getUserId(ctx, args.token);
    const allowed = await canAccessStorage(ctx, user, args.storageId);
    if (!allowed) return null;

    try {
      return await ctx.storage.getUrl(args.storageId as Id<"_storage">);
    } catch {
      return null;
    }
  },
});
