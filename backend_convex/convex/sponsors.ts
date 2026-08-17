import { v } from "convex/values";
import { internalMutation, mutation, query } from "./_generated/server";
import type { QueryCtx } from "./_generated/server";
import type { Doc } from "./_generated/dataModel";
import { getAuthAdminCTId } from "./utils";
import { isSponsorPubliclyVisible } from "./lib/sponsorVisibility";
import { resolveStorageRefUrl } from "./lib/storageUrl";

async function enrichSponsor(ctx: QueryCtx, sponsor: Doc<"sponsors">) {
  const logoUrl = await resolveStorageRefUrl(ctx, sponsor.logoStorageId);
  const tvLogoUrl = await resolveStorageRefUrl(ctx, sponsor.tvLogoStorageId);
  let planName: string | undefined;
  if (sponsor.planId) {
    const plan = await ctx.db.get(sponsor.planId);
    planName = plan?.name;
  }
  return { ...sponsor, logoUrl, tvLogoUrl, planName };
}

export const list = query({
  args: { token: v.string() },
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTId(ctx, args.token);
    const sponsors = await ctx.db
      .query("sponsors")
      .withIndex("by_ct", (q) => q.eq("ctId", ctId))
      .collect();
    const sorted = sponsors.sort((a, b) => (a.order ?? 0) - (b.order ?? 0));
    return Promise.all(sorted.map((s) => enrichSponsor(ctx, s)));
  },
});

export const listVisiblePublic = query({
  args: { ctId: v.id("cts") },
  handler: async (ctx, args) => {
    const sponsors = await ctx.db
      .query("sponsors")
      .withIndex("by_ct", (q) => q.eq("ctId", args.ctId))
      .collect();
    const visible = sponsors
      .filter((s) => s.showOnSite && isSponsorPubliclyVisible(s))
      .sort((a, b) => (a.order ?? 0) - (b.order ?? 0));
    return Promise.all(visible.map((s) => enrichSponsor(ctx, s)));
  },
});

export const listForTv = query({
  args: { ctId: v.id("cts") },
  handler: async (ctx, args) => {
    const sponsors = await ctx.db
      .query("sponsors")
      .withIndex("by_ct", (q) => q.eq("ctId", args.ctId))
      .collect();
    const visible = sponsors
      .filter((s) => s.showOnTv && isSponsorPubliclyVisible(s))
      .sort((a, b) => (a.order ?? 0) - (b.order ?? 0));
    return Promise.all(visible.map((s) => enrichSponsor(ctx, s)));
  },
});

export const listForFightCard = query({
  args: { ctId: v.id("cts") },
  handler: async (ctx, args) => {
    const sponsors = await ctx.db
      .query("sponsors")
      .withIndex("by_ct", (q) => q.eq("ctId", args.ctId))
      .collect();
    const visible = sponsors
      .filter((s) => s.showOnFightCard && isSponsorPubliclyVisible(s))
      .sort((a, b) => (a.order ?? 0) - (b.order ?? 0));
    return Promise.all(
      visible.map(async (s) => ({
        name: s.name,
        url: await resolveStorageRefUrl(ctx, s.logoStorageId),
      })),
    );
  },
});

export const create = mutation({
  args: {
    token: v.string(),
    name: v.string(),
    logoStorageId: v.id("_storage"),
    tvLogoStorageId: v.optional(v.id("_storage")),
    email: v.optional(v.string()),
    phone: v.optional(v.string()),
    website: v.optional(v.string()),
    showOnSite: v.optional(v.boolean()),
    showOnTv: v.optional(v.boolean()),
    showOnFightCard: v.optional(v.boolean()),
  },
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTId(ctx, args.token);
    const all = await ctx.db
      .query("sponsors")
      .withIndex("by_ct", (q) => q.eq("ctId", ctId))
      .collect();
    const now = Date.now();
    return await ctx.db.insert("sponsors", {
      ctId,
      name: args.name.trim(),
      email: args.email?.trim() || undefined,
      phone: args.phone?.trim() || undefined,
      website: args.website?.trim() || undefined,
      logoStorageId: args.logoStorageId,
      tvLogoStorageId: args.tvLogoStorageId,
      source: "manual",
      status: "active",
      paymentStatus: "paid",
      showOnSite: args.showOnSite ?? true,
      showOnTv: args.showOnTv ?? true,
      showOnFightCard: args.showOnFightCard ?? true,
      order: all.length,
      createdAt: now,
      updatedAt: now,
    });
  },
});

export const update = mutation({
  args: {
    token: v.string(),
    id: v.id("sponsors"),
    name: v.optional(v.string()),
    logoStorageId: v.optional(v.id("_storage")),
    tvLogoStorageId: v.optional(v.union(v.id("_storage"), v.null())),
    email: v.optional(v.string()),
    phone: v.optional(v.string()),
    website: v.optional(v.string()),
    status: v.optional(v.union(v.literal("active"), v.literal("inactive"), v.literal("pending"))),
    showOnSite: v.optional(v.boolean()),
    showOnTv: v.optional(v.boolean()),
    showOnFightCard: v.optional(v.boolean()),
  },
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTId(ctx, args.token);
    const sponsor = await ctx.db.get(args.id);
    if (!sponsor || sponsor.ctId !== ctId) {
      throw new Error("Patrocinador não encontrado.");
    }

    const { token, id, ...fields } = args;
    
    // Filter undefined fields to avoid unintended replacement
    const patch: any = {};
    for (const [key, value] of Object.entries(fields)) {
      if (value !== undefined) {
        patch[key] = value;
      }
    }

    if (patch.tvLogoStorageId === null) {
      delete patch.tvLogoStorageId;
      const { tvLogoStorageId, ...rest } = sponsor;
      await ctx.db.replace(id, {
        ...rest,
        ...patch,
        updatedAt: Date.now(),
      });
    } else {
      await ctx.db.patch(id, { ...patch, updatedAt: Date.now() });
    }
  },
});

export const remove = mutation({
  args: { token: v.string(), id: v.id("sponsors") },
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTId(ctx, args.token);
    const sponsor = await ctx.db.get(args.id);
    if (!sponsor || sponsor.ctId !== ctId) {
      throw new Error("Patrocinador não encontrado.");
    }
    await ctx.db.delete(args.id);
  },
});

export const reorder = mutation({
  args: {
    token: v.string(),
    orders: v.array(v.object({ id: v.id("sponsors"), order: v.number() })),
  },
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTId(ctx, args.token);
    for (const item of args.orders) {
      const sponsor = await ctx.db.get(item.id);
      if (!sponsor || sponsor.ctId !== ctId) continue;
      await ctx.db.patch(item.id, { order: item.order, updatedAt: Date.now() });
    }
  },
});

export const migrateDefaultSponsorsToSponsors = internalMutation({
  args: { ctId: v.id("cts") },
  handler: async (ctx, args) => {
    const ct = await ctx.db.get(args.ctId);
    if (!ct?.defaultSponsors?.length) return { migrated: 0 };

    const existing = await ctx.db
      .query("sponsors")
      .withIndex("by_ct", (q) => q.eq("ctId", args.ctId))
      .first();
    if (existing) return { migrated: 0, skipped: true };

    const now = Date.now();
    let count = 0;
    for (let i = 0; i < ct.defaultSponsors.length; i++) {
      const s = ct.defaultSponsors[i]!;
      await ctx.db.insert("sponsors", {
        ctId: args.ctId,
        name: s.name?.trim() || `Patrocinador ${i + 1}`,
        logoStorageId: s.storageId,
        source: "manual",
        status: "active",
        paymentStatus: "paid",
        showOnSite: true,
        showOnTv: true,
        showOnFightCard: true,
        order: i,
        createdAt: now,
        updatedAt: now,
      });
      count++;
    }
    return { migrated: count };
  },
});

export const ensureMigratedForCt = mutation({
  args: { token: v.string() },
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTId(ctx, args.token);
    const ct = await ctx.db.get(ctId);
    if (!ct?.defaultSponsors?.length) return { migrated: 0 };

    const existing = await ctx.db
      .query("sponsors")
      .withIndex("by_ct", (q) => q.eq("ctId", ctId))
      .first();
    if (existing) return { migrated: 0, skipped: true };

    const now = Date.now();
    let count = 0;
    for (let i = 0; i < ct.defaultSponsors.length; i++) {
      const s = ct.defaultSponsors[i]!;
      await ctx.db.insert("sponsors", {
        ctId,
        name: s.name?.trim() || `Patrocinador ${i + 1}`,
        logoStorageId: s.storageId,
        source: "manual",
        status: "active",
        paymentStatus: "paid",
        showOnSite: true,
        showOnTv: true,
        showOnFightCard: true,
        order: i,
        createdAt: now,
        updatedAt: now,
      });
      count++;
    }
    return { migrated: count };
  },
});
