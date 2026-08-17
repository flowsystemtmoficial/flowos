import { v } from "convex/values";

import {
  mutation,
} from "../_generated/server";

import {
  resolveCtByDomain,
  assertEventsEnabled,
} from "../utils";


import type { Doc } from "../_generated/dataModel";





export const eventTypeValidator = v.union(
  v.literal("graduation"),
  v.literal("tournament"),
  v.literal("seminar"),
);

export const eventStatusValidator = v.union(
  v.literal("draft"),
  v.literal("published"),
  v.literal("cancelled"),
  v.literal("completed"),
);

export const eventVisibilityValidator = v.union(v.literal("internal"), v.literal("public"));

export const registrationStatusValidator = v.union(
  v.literal("pending"),
  v.literal("confirmed"),
  v.literal("cancelled"),
  v.literal("waitlist"),
  v.literal("checked_in"),
);


const sponsorItemValidator = v.object({
  name: v.optional(v.string()),
  storageId: v.id("_storage"),
});











export const generatePublicUploadUrl = mutation({
  args: {
    subdomain: v.optional(v.string()),
    customDomain: v.optional(v.string()),
  },
  handler: async (ctx, args) => {
    let ct: Doc<"cts"> | null = null;
    if (args.customDomain) {
      ct = await resolveCtByDomain(ctx, args.customDomain, true);
    } else if (args.subdomain) {
      ct = await resolveCtByDomain(ctx, args.subdomain, false);
    }
    if (!ct) throw new Error("Centro de treinamento não encontrado.");
    await assertEventsEnabled(ctx, ct._id);
    return await ctx.storage.generateUploadUrl();
  },
});