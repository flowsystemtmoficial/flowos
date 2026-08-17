import { v } from "convex/values";


import {
  mutation,
  internalQuery,
  type MutationCtx,
} from "../_generated/server";


import { getUserId } from "../utils";






import type { Id } from "../_generated/dataModel";



















function normalizeRegistrationEmail(email: string): string {
  return email.trim().toLowerCase();
}


async function revertCouponUsesForPayment(ctx: MutationCtx, paymentId: Id<"payments">) {
  const uses = await ctx.db
    .query("discountCouponUses")
    .withIndex("by_payment", (q) => q.eq("paymentId", paymentId))
    .collect();

  for (const use of uses) {
    const coupon = await ctx.db.get(use.couponId);
    if (coupon && coupon.usedCount > 0) {
      await ctx.db.patch(use.couponId, {
        usedCount: coupon.usedCount - 1,
        updatedAt: Date.now(),
      });
    }
    await ctx.db.delete(use._id);
  }
}



export const getInternalStudent = internalQuery({
  args: { id: v.id("members") },
  handler: async (ctx, args) => {
    return await ctx.db.get(args.id);
  },
});

export const completeStudentOnboardingBypass = mutation({
  args: {
    token: v.string(),
  },
  handler: async (ctx, args) => {
    const user = await getUserId(ctx, args.token);
    const student = await ctx.db
      .query("members")
      .withIndex("by_userId", (q) => q.eq("userId", user._id))
      .unique();
    if (!student) {
      throw new Error("Cadastro de aluno não encontrado para este usuário.");
    }

    if (!student.birthDate || !student.planId || !student.categoryId) {
      throw new Error("Dados de onboarding incompletos para atalho.");
    }

    // Update user
    await ctx.db.patch(user._id, {
      birthDate: student.birthDate,
      onboardingCompleted: true,
    });

    return { success: true };
  },
});