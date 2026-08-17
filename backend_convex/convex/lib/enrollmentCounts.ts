import type { Id } from "../_generated/dataModel";
import type { MutationCtx } from "../_generated/server";

export async function adjustCategoryEnrollmentCount(
  ctx: MutationCtx,
  categoryId: Id<"categories">,
  delta: number,
) {
  const category = await ctx.db.get(categoryId);
  if (!category) return;
  const current = category.activeEnrollmentCount ?? 0;
  await ctx.db.patch(categoryId, {
    activeEnrollmentCount: Math.max(0, current + delta),
  });
}

export async function onEnrollmentActivated(ctx: MutationCtx, categoryId: Id<"categories">) {
  await adjustCategoryEnrollmentCount(ctx, categoryId, 1);
}

export async function onEnrollmentDeactivated(ctx: MutationCtx, categoryId: Id<"categories">) {
  await adjustCategoryEnrollmentCount(ctx, categoryId, -1);
}
