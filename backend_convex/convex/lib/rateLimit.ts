import type { MutationCtx } from "../_generated/server";

const DEFAULT_WINDOW_MS = 60 * 60 * 1000; // 1 hour
const DEFAULT_MAX_PER_WINDOW = 30;

export async function checkRateLimit(
  ctx: MutationCtx,
  key: string,
  options?: { windowMs?: number; maxPerWindow?: number },
): Promise<boolean> {
  const windowMs = options?.windowMs ?? DEFAULT_WINDOW_MS;
  const maxPerWindow = options?.maxPerWindow ?? DEFAULT_MAX_PER_WINDOW;
  const now = Date.now();

  const limit = await ctx.db
    .query("rateLimits")
    .withIndex("by_key", (q) => q.eq("key", key))
    .unique();

  if (!limit) {
    await ctx.db.insert("rateLimits", {
      key,
      count: 1,
      lastReset: now,
    });
    return true;
  }

  if (now - limit.lastReset > windowMs) {
    await ctx.db.patch(limit._id, { count: 1, lastReset: now });
    return true;
  }

  if (limit.count >= maxPerWindow) {
    return false;
  }

  await ctx.db.patch(limit._id, { count: limit.count + 1 });
  return true;
}

export async function assertRateLimit(
  ctx: MutationCtx,
  key: string,
  options?: { windowMs?: number; maxPerWindow?: number; message?: string },
): Promise<void> {
  const allowed = await checkRateLimit(ctx, key, options);
  if (!allowed) {
    throw new Error(options?.message ?? "Muitas tentativas. Tente novamente mais tarde.");
  }
}
