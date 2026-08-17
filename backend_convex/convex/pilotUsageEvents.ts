import { v } from "convex/values";
import { internalMutation, query } from "./_generated/server";
import { assertAdminAccess } from "./utils";

function safeJsonStringify(input: unknown): string | undefined {
  if (input === undefined) return undefined;
  try {
    return JSON.stringify(input);
  } catch {
    return undefined;
  }
}

/**
 * Tracking mínimo do piloto (append-only).
 * - Sempre com ctId
 * - Sem PII e sem dados sensíveis (Pix key, token, QR, etc.)
 */
export const internalTrack = internalMutation({
  args: {
    ctId: v.id("cts"),
    eventType: v.string(),
    relatedEntityId: v.optional(v.string()),
    metadata: v.optional(v.any()),
  },
  handler: async (ctx, args) => {
    const now = Date.now();
    await ctx.db.insert("pilotUsageEvents", {
      ctId: args.ctId,
      eventType: args.eventType,
      relatedEntityId: args.relatedEntityId?.trim() || undefined,
      metadata: safeJsonStringify(args.metadata),
      createdAt: now,
    });
  },
});

export const listRecentByCt = query({
  args: {
    adminPassword: v.string(),
    ctId: v.id("cts"),
    limit: v.optional(v.number()),
  },
  handler: async (ctx, args) => {
    await assertAdminAccess(ctx, args.adminPassword);
    const limit = Math.min(Math.max(args.limit ?? 100, 1), 500);

    return await ctx.db
      .query("pilotUsageEvents")
      .withIndex("by_ct_created", (q) => q.eq("ctId", args.ctId))
      .order("desc")
      .take(limit);
  },
});

export const getFunnelStatsByCt = query({
  args: {
    adminPassword: v.string(),
    ctId: v.id("cts"),
    from: v.optional(v.number()),
    to: v.optional(v.number()),
  },
  handler: async (ctx, args) => {
    await assertAdminAccess(ctx, args.adminPassword);

    // Volume por CT deve ser baixo; primeiro piloto. Coleta e agrega.
    // (Sem Date.now() aqui; somente argumentos determinísticos.)
    const all = await ctx.db
      .query("pilotUsageEvents")
      .withIndex("by_ct", (q) => q.eq("ctId", args.ctId))
      .collect();

    const from = args.from ?? 0;
    const to = args.to ?? Number.MAX_SAFE_INTEGER;
    const events = all.filter((e) => e.createdAt >= from && e.createdAt <= to);

    const counts: Record<string, number> = {};
    for (const ev of events) {
      counts[ev.eventType] = (counts[ev.eventType] ?? 0) + 1;
    }

    return { total: events.length, counts };
  },
});
