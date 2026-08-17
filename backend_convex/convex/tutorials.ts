// @ts-nocheck
import { v } from "convex/values";
import { mutation, query } from "./_generated/server";
import type { Id } from "./_generated/dataModel";
import { getAuthAdminCTId, resolveCtByDomain, assertSiteEnabled, isSiteEnabled } from "./utils";
import { parseYoutubeVideoId } from "./lib/youtube";

async function resolveVideoUrl(
  ctx: { storage: { getUrl: (id: Id<"_storage">) => Promise<string | null> } },
  videoStorageId?: Id<"_storage">,
): Promise<string | undefined> {
  if (!videoStorageId) return undefined;
  try {
    return (await ctx.storage.getUrl(videoStorageId)) ?? undefined;
  } catch {
    return undefined;
  }
}

function sortTutorials<T extends { sortOrder?: number; createdAt: number }>(rows: T[]): T[] {
  return [...rows].sort((a, b) => {
    const ao = a.sortOrder ?? Number.MAX_SAFE_INTEGER;
    const bo = b.sortOrder ?? Number.MAX_SAFE_INTEGER;
    if (ao !== bo) return ao - bo;
    return b.createdAt - a.createdAt;
  });
}

async function countActiveTutorials(
  ctx: { db: { query: (table: "ctTutorials") => any } },
  ctId: Id<"cts">,
): Promise<number> {
  const rows = await ctx.db
    .query("ctTutorials")
    .withIndex("by_ct_active", (q: any) => q.eq("ctId", ctId).eq("active", true))
    .collect();
  return rows.length;
}

export const listAdmin = query({
  args: { token: v.string() },
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTId(ctx, args.token);
    if (!(await isSiteEnabled(ctx, ctId))) return [];
    const rows = await ctx.db
      .query("ctTutorials")
      .withIndex("by_ct", (q) => q.eq("ctId", ctId))
      .collect();

    const sorted = sortTutorials(rows);
    return await Promise.all(
      sorted.map(async (row) => {
        const videoUrl =
          row.sourceType === "upload" ? await resolveVideoUrl(ctx, row.videoStorageId) : undefined;
        return { ...row, videoUrl };
      }),
    );
  },
});

export const upsert = mutation({
  args: {
    token: v.string(),
    id: v.optional(v.id("ctTutorials")),
    title: v.string(),
    description: v.optional(v.string()),
    sourceType: v.union(v.literal("youtube"), v.literal("upload")),
    youtubeInput: v.optional(v.string()),
    videoStorageId: v.optional(v.id("_storage")),
    sortOrder: v.optional(v.number()),
    active: v.boolean(),
  },
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTId(ctx, args.token);
    await assertSiteEnabled(ctx, ctId);
    if (!args.title.trim()) throw new Error("Título é obrigatório.");

    let youtubeVideoId: string | undefined;
    let videoStorageId: Id<"_storage"> | undefined;

    if (args.sourceType === "youtube") {
      const parsed = parseYoutubeVideoId(args.youtubeInput ?? "");
      if (!parsed) {
        throw new Error("Informe um link ou ID válido do YouTube.");
      }
      youtubeVideoId = parsed;
    } else {
      if (!args.videoStorageId) {
        throw new Error("Envie um arquivo de vídeo ou selecione um já enviado.");
      }
      videoStorageId = args.videoStorageId;
    }

    const now = Date.now();
    const patch = {
      title: args.title.trim(),
      description: args.description?.trim() || undefined,
      sourceType: args.sourceType,
      youtubeVideoId: args.sourceType === "youtube" ? youtubeVideoId : undefined,
      videoStorageId: args.sourceType === "upload" ? videoStorageId : undefined,
      sortOrder: args.sortOrder,
      active: args.active,
      updatedAt: now,
    };

    if (args.id) {
      const existing = await ctx.db.get(args.id);
      if (!existing || existing.ctId !== ctId) {
        throw new Error("Tutorial não encontrado ou sem permissão.");
      }
      await ctx.db.patch(args.id, patch);
      return args.id;
    }

    return await ctx.db.insert("ctTutorials", {
      ctId,
      ...patch,
      createdAt: now,
    });
  },
});

export const remove = mutation({
  args: {
    token: v.string(),
    id: v.id("ctTutorials"),
  },
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTId(ctx, args.token);
    await assertSiteEnabled(ctx, ctId);
    const existing = await ctx.db.get(args.id);
    if (!existing || existing.ctId !== ctId) {
      throw new Error("Tutorial não encontrado ou sem permissão.");
    }
    await ctx.db.delete(args.id);
  },
});

export const listPublicByDomain = query({
  args: {
    subdomain: v.string(),
    isCustom: v.optional(v.boolean()),
  },
  handler: async (ctx, args) => {
    const ct = await resolveCtByDomain(ctx, args.subdomain, !!args.isCustom);
    if (!ct || !(await isSiteEnabled(ctx, ct._id))) return [];

    const rows = await ctx.db
      .query("ctTutorials")
      .withIndex("by_ct_active", (q) => q.eq("ctId", ct._id).eq("active", true))
      .collect();

    const sorted = sortTutorials(rows);
    return await Promise.all(
      sorted.map(async (row) => {
        const videoUrl =
          row.sourceType === "upload" ? await resolveVideoUrl(ctx, row.videoStorageId) : undefined;
        return {
          _id: row._id,
          title: row.title,
          description: row.description,
          sourceType: row.sourceType,
          youtubeVideoId: row.youtubeVideoId,
          videoUrl,
          sortOrder: row.sortOrder,
        };
      }),
    );
  },
});

export const countPublicByDomain = query({
  args: {
    subdomain: v.string(),
    isCustom: v.optional(v.boolean()),
  },
  handler: async (ctx, args) => {
    const ct = await resolveCtByDomain(ctx, args.subdomain, !!args.isCustom);
    if (!ct || !(await isSiteEnabled(ctx, ct._id))) return 0;
    return countActiveTutorials(ctx, ct._id);
  },
});
