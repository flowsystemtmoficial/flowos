// @ts-nocheck
import { v } from "convex/values";
import { mutation, query, type QueryCtx } from "./_generated/server";
import { Doc, Id } from "./_generated/dataModel";
import { getUserId, isSuperAdminPassword } from "./utils";

async function checkAccess(ctx: any, args: { token?: string; adminPassword?: string }) {
  if (args.adminPassword && isSuperAdminPassword(args.adminPassword)) {
    return { type: "admin" as const };
  }

  if (args.token) {
    try {
      const user = await getUserId(ctx, args.token);
      if (user) {
        return { type: "user" as const, user };
      }
    } catch {
      // Token inválido
    }
  }

  throw new Error("Acesso negado. Autenticação inválida.");
}

function assertNonNegativeMetric(value: number, field: string) {
  if (!Number.isFinite(value) || value < 0) {
    throw new Error(`${field} deve ser um número maior ou igual a zero.`);
  }
}

const postStatusValidator = v.union(
  v.literal("draft"),
  v.literal("scheduled"),
  v.literal("published"),
  v.literal("error"),
);

const postTypeValidator = v.union(
  v.literal("feed_photo"),
  v.literal("carousel"),
  v.literal("reel"),
  v.literal("story"),
);

const postContentFieldsValidator = {
  postType: v.optional(postTypeValidator),
  script: v.optional(v.string()),
};

function normalizePostTypeAndMedia(args: {
  postType?: "feed_photo" | "carousel" | "reel" | "story";
  mediaType: "image" | "video";
}): {
  postType: "feed_photo" | "carousel" | "reel" | "story";
  mediaType: "image" | "video";
} {
  const postType =
    args.postType ?? (args.mediaType === "video" ? "reel" : "feed_photo");
  const mediaType =
    postType === "reel" || postType === "story" ? "video" : args.mediaType;
  return { postType, mediaType };
}

const metricsFieldsValidator = {
  isPosted: v.optional(v.boolean()),
  postedAt: v.optional(v.number()),
  views: v.optional(v.number()),
  likes: v.optional(v.number()),
  comments: v.optional(v.number()),
  instagramMediaId: v.optional(v.string()),
  metricsSyncedAt: v.optional(v.number()),
};

function validateMetricsFields(args: {
  views?: number;
  likes?: number;
  comments?: number;
}) {
  if (args.views !== undefined) assertNonNegativeMetric(args.views, "Visualizações");
  if (args.likes !== undefined) assertNonNegativeMetric(args.likes, "Curtidas");
  if (args.comments !== undefined) assertNonNegativeMetric(args.comments, "Comentários");
}

function buildPostedPatch(
  post: Doc<"editorialPosts">,
  isPosted: boolean,
): Partial<Doc<"editorialPosts">> {
  if (isPosted) {
    return {
      isPosted: true,
      status: "published",
      postedAt: post.postedAt ?? Date.now(),
    };
  }

  const now = Date.now();
  const status =
    post.scheduledAt <= now
      ? "scheduled"
      : post.status === "published"
        ? "scheduled"
        : post.status;

  return { isPosted: false, status };
}

function assertPostAccess(
  auth: Awaited<ReturnType<typeof checkAccess>>,
  post: Doc<"editorialPosts">,
) {
  if (auth.type === "user" && auth.user.ctId !== post.ctId) {
    throw new Error("Não autorizado a alterar este post");
  }
}

function resolveScopeCtId(
  auth: Awaited<ReturnType<typeof checkAccess>>,
  ctIdArg?: Id<"cts">,
): Id<"cts"> | undefined {
  if (auth.type === "user") return auth.user.ctId ?? undefined;
  return ctIdArg;
}

async function getProfileForScope(ctx: QueryCtx, ctId: Id<"cts"> | undefined) {
  if (ctId) {
    return await ctx.db
      .query("editorialInstagramProfiles")
      .withIndex("by_ct", (q) => q.eq("ctId", ctId))
      .first();
  }
  return await ctx.db
    .query("editorialInstagramProfiles")
    .filter((q) => q.eq(q.field("ctId"), undefined))
    .first();
}

const instagramProfileFieldsValidator = {
  instagramUsername: v.optional(v.string()),
  bio: v.optional(v.string()),
  followersCount: v.optional(v.number()),
  highlights: v.optional(v.array(v.string())),
};

export const getInstagramProfile = query({
  args: {
    token: v.optional(v.string()),
    adminPassword: v.optional(v.string()),
    ctId: v.optional(v.id("cts")),
  },
  handler: async (ctx, args) => {
    const auth = await checkAccess(ctx, args).catch(() => null);
    if (!auth) return null;

    const scopeCtId = resolveScopeCtId(auth, args.ctId);
    const profile = await getProfileForScope(ctx, scopeCtId);
    if (!profile) return null;

    return {
      instagramUsername: profile.instagramUsername ?? "",
      bio: profile.bio ?? "",
      followersCount: profile.followersCount ?? 0,
      highlights: profile.highlights ?? [],
      updatedAt: profile.updatedAt,
    };
  },
});

export const upsertInstagramProfile = mutation({
  args: {
    token: v.optional(v.string()),
    adminPassword: v.optional(v.string()),
    ctId: v.optional(v.id("cts")),
    ...instagramProfileFieldsValidator,
  },
  handler: async (ctx, args) => {
    const auth = await checkAccess(ctx, { token: args.token, adminPassword: args.adminPassword });
    const { token, adminPassword, ctId: ctIdArg, followersCount, ...rest } = args;

    if (followersCount !== undefined) {
      assertNonNegativeMetric(followersCount, "Seguidores");
    }

    const scopeCtId = resolveScopeCtId(auth, ctIdArg);
    const instagramUsername = rest.instagramUsername?.trim().replace(/^@/, "") || undefined;
    const bio = rest.bio?.trim() || undefined;
    const highlights =
      rest.highlights?.map((h) => h.trim()).filter(Boolean) ?? undefined;

    const patch = {
      instagramUsername,
      bio,
      followersCount,
      highlights: highlights?.length ? highlights : undefined,
      updatedAt: Date.now(),
    };

    const existing = await getProfileForScope(ctx, scopeCtId);
    if (existing) {
      await ctx.db.patch(existing._id, patch);
      return existing._id;
    }

    return await ctx.db.insert("editorialInstagramProfiles", {
      ctId: scopeCtId,
      ...patch,
    });
  },
});

export const list = query({
  args: {
    token: v.optional(v.string()),
    adminPassword: v.optional(v.string()),
    ctId: v.optional(v.id("cts")),
  },
  handler: async (ctx, args) => {
    const auth = await checkAccess(ctx, args).catch(() => null);
    if (!auth) return [];

    if (auth.type === "admin") {
      if (args.ctId) {
        return await ctx.db
          .query("editorialPosts")
          .withIndex("by_ct", (q) => q.eq("ctId", args.ctId))
          .order("desc")
          .collect();
      }
      return await ctx.db
        .query("editorialPosts")
        .filter((q) => q.eq(q.field("ctId"), undefined))
        .order("desc")
        .collect();
    }

    if (auth.type === "user") {
      const ctId = auth.user.ctId;
      if (!ctId) return [];
      return await ctx.db
        .query("editorialPosts")
        .withIndex("by_ct", (q) => q.eq("ctId", ctId))
        .order("desc")
        .collect();
    }

    return [];
  },
});

export const create = mutation({
  args: {
    token: v.optional(v.string()),
    adminPassword: v.optional(v.string()),
    title: v.string(),
    caption: v.string(),
    hashtags: v.optional(v.string()),
    mediaUrls: v.array(v.string()),
    mediaType: v.union(v.literal("image"), v.literal("video")),
    scheduledAt: v.number(),
    status: postStatusValidator,
    campaign: v.optional(v.string()),
    ...postContentFieldsValidator,
    ...metricsFieldsValidator,
  },
  handler: async (ctx, args) => {
    const auth = await checkAccess(ctx, { token: args.token, adminPassword: args.adminPassword });
    const { token, adminPassword, ...data } = args;

    validateMetricsFields(data);
    const { postType, mediaType } = normalizePostTypeAndMedia(data);
    const script = data.script?.trim() || undefined;

    let ctId = undefined;
    if (auth.type === "user") {
      ctId = auth.user.ctId;
    }

    const isPosted = data.isPosted ?? false;
    const postedAt = isPosted ? (data.postedAt ?? Date.now()) : data.postedAt;

    const postId = await ctx.db.insert("editorialPosts", {
      ...data,
      postType,
      mediaType,
      script,
      ctId,
      isPosted,
      postedAt,
      status: isPosted ? "published" : data.status,
      createdAt: Date.now(),
      updatedAt: Date.now(),
    });

    return postId;
  },
});

export const update = mutation({
  args: {
    token: v.optional(v.string()),
    adminPassword: v.optional(v.string()),
    id: v.id("editorialPosts"),
    title: v.string(),
    caption: v.string(),
    hashtags: v.optional(v.string()),
    mediaUrls: v.array(v.string()),
    mediaType: v.union(v.literal("image"), v.literal("video")),
    scheduledAt: v.number(),
    status: postStatusValidator,
    campaign: v.optional(v.string()),
    ...postContentFieldsValidator,
    ...metricsFieldsValidator,
  },
  handler: async (ctx, args) => {
    const auth = await checkAccess(ctx, { token: args.token, adminPassword: args.adminPassword });
    const { token, adminPassword, id, ...data } = args;

    const post = await ctx.db.get(id);
    if (!post) throw new Error("Post não encontrado");

    assertPostAccess(auth, post);
    validateMetricsFields(data);
    const { postType, mediaType } = normalizePostTypeAndMedia({
      postType: data.postType ?? post.postType ?? undefined,
      mediaType: data.mediaType,
    });
    const script = data.script !== undefined ? data.script.trim() || undefined : post.script;

    const isPosted = data.isPosted ?? post.isPosted ?? false;
    let postedAt = data.postedAt;
    let status = data.status;

    if (data.isPosted !== undefined) {
      const postedPatch = buildPostedPatch(post, data.isPosted);
      status = postedPatch.status ?? status;
      postedAt = postedPatch.postedAt ?? postedAt;
    } else if (isPosted && !postedAt) {
      postedAt = post.postedAt ?? Date.now();
      status = status === "draft" ? "published" : status;
    }

    await ctx.db.patch(id, {
      ...data,
      postType,
      mediaType,
      script,
      isPosted,
      postedAt,
      status,
      updatedAt: Date.now(),
    });

    return id;
  },
});

/** Atualização parcial (lista inline). syncPostMetrics (action) reservada para API Instagram. */
export const patchPost = mutation({
  args: {
    token: v.optional(v.string()),
    adminPassword: v.optional(v.string()),
    id: v.id("editorialPosts"),
    isPosted: v.optional(v.boolean()),
    views: v.optional(v.number()),
    likes: v.optional(v.number()),
    comments: v.optional(v.number()),
    instagramMediaId: v.optional(v.string()),
    script: v.optional(v.string()),
  },
  handler: async (ctx, args) => {
    const auth = await checkAccess(ctx, { token: args.token, adminPassword: args.adminPassword });
    const { token, adminPassword, id, ...updates } = args;

    const post = await ctx.db.get(id);
    if (!post) throw new Error("Post não encontrado");

    assertPostAccess(auth, post);
    validateMetricsFields(updates);

    const patch: Partial<Doc<"editorialPosts">> = { updatedAt: Date.now() };

    if (updates.views !== undefined) patch.views = updates.views;
    if (updates.likes !== undefined) patch.likes = updates.likes;
    if (updates.comments !== undefined) patch.comments = updates.comments;
    if (updates.instagramMediaId !== undefined) {
      patch.instagramMediaId = updates.instagramMediaId.trim() || undefined;
    }
    if (updates.script !== undefined) {
      patch.script = updates.script.trim() || undefined;
    }

    if (updates.isPosted !== undefined) {
      Object.assign(patch, buildPostedPatch(post, updates.isPosted));
    }

    await ctx.db.patch(id, patch);
    return id;
  },
});

export const remove = mutation({
  args: {
    token: v.optional(v.string()),
    adminPassword: v.optional(v.string()),
    id: v.id("editorialPosts"),
  },
  handler: async (ctx, args) => {
    const auth = await checkAccess(ctx, { token: args.token, adminPassword: args.adminPassword });

    const post = await ctx.db.get(args.id);
    if (!post) throw new Error("Post não encontrado");

    if (auth.type === "user" && auth.user.ctId !== post.ctId) {
      throw new Error("Não autorizado a excluir este post");
    }

    await ctx.db.delete(args.id);
    return args.id;
  },
});
