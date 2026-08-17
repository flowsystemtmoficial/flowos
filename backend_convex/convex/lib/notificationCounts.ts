import type { Id } from "../_generated/dataModel";
import type { MutationCtx } from "../_generated/server";

export async function incrementUnreadNotificationCount(
  ctx: MutationCtx,
  userId: Id<"users">,
  delta = 1,
) {
  const user = await ctx.db.get(userId);
  if (!user) return;
  const current = user.unreadNotificationCount ?? 0;
  await ctx.db.patch(userId, {
    unreadNotificationCount: Math.max(0, current + delta),
  });
}

export async function decrementUnreadNotificationCount(
  ctx: MutationCtx,
  userId: Id<"users">,
  delta = 1,
) {
  await incrementUnreadNotificationCount(ctx, userId, -delta);
}

export async function resetUnreadNotificationCount(ctx: MutationCtx, userId: Id<"users">) {
  await ctx.db.patch(userId, { unreadNotificationCount: 0 });
}
