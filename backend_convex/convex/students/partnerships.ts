import { v } from "convex/values";


import {
  mutation,
  type MutationCtx,
} from "../_generated/server";


import { getAuthCTId } from "../utils";






import type { Id } from "../_generated/dataModel";


import {
  ensurePartnershipMonthlyPaymentsForCt,
} from "../lib/ensureMonthlyPayments";


import {
  buildMonthlyDueDate,
  getCurrentReferenceMonth,
} from "../lib/referenceMonth";










function getCalendarReferenceMonth(now = new Date()): string {
  return getCurrentReferenceMonth(now);
}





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



export const convertToPartnership = mutation({
  args: {
    token: v.string(),
    studentId: v.id("members"),
    referenceMonth: v.optional(v.string()),
  },
  handler: async (ctx, args) => {
    const ctId = await getAuthCTId(ctx, args.token);
    const student = await ctx.db.get(args.studentId);
    if (!student || student.ctId !== ctId) {
      throw new Error("Aluno não encontrado.");
    }
    if (
      student.partnershipApprovalStatus === "pending" ||
      student.partnershipApprovalStatus === "approved"
    ) {
      throw new Error("Este aluno já está em parceria.");
    }

    if (student.planId) {
      const plan = await ctx.db.get(student.planId);
      if (plan?.type === "daily") {
        throw new Error("Parceria aplica-se apenas a planos mensais.");
      }
    }

    const referenceMonth = args.referenceMonth ?? getCalendarReferenceMonth();

    await ctx.db.patch(student._id, {
      partnershipApprovalStatus: "approved",
      discountAmount: student.monthlyAmount,
      finalAmount: 0,
      paymentStatus: "paid",
      updatedAt: Date.now(),
    });

    await ensurePartnershipMonthlyPaymentsForCt(ctx, ctId, referenceMonth);

    await ctx.db.insert("auditLogs", {
      action: "PARTNERSHIP_CONVERTED",
      details: `Aluno ${student.name} convertido para parceria (mensalidade isenta).`,
      createdAt: Date.now(),
    });

    return { success: true };
  },
});

export const approvePartnership = mutation({
  args: {
    token: v.string(),
    studentId: v.id("members"),
  },
  handler: async (ctx, args) => {
    const ctId = await getAuthCTId(ctx, args.token);
    const student = await ctx.db.get(args.studentId);
    if (!student || student.ctId !== ctId) {
      throw new Error("Aluno não encontrado.");
    }
    if (student.partnershipApprovalStatus !== "pending") {
      throw new Error("Não há solicitação de parceria aguardando aprovação para este aluno.");
    }

    const currentMonth = getCalendarReferenceMonth();

    await ctx.db.patch(student._id, {
      partnershipApprovalStatus: "approved",
      finalAmount: 0,
      paymentStatus: "paid",
      updatedAt: Date.now(),
    });

    await ensurePartnershipMonthlyPaymentsForCt(ctx, ctId, currentMonth);

    await ctx.db.insert("auditLogs", {
      action: "PARTNERSHIP_APPROVED",
      details: `Parceria aprovada para o aluno ${student.name}.`,
      createdAt: Date.now(),
    });

    return { success: true };
  },
});

export const repairPartnershipPayments = mutation({
  args: {
    token: v.string(),
    referenceMonth: v.optional(v.string()),
  },
  handler: async (ctx, args) => {
    const ctId = await getAuthCTId(ctx, args.token);
    const referenceMonth = args.referenceMonth ?? getCalendarReferenceMonth();

    const result = await ensurePartnershipMonthlyPaymentsForCt(ctx, ctId, referenceMonth);

    return {
      repairedStudents: result.created + result.closed,
      repairedPayments: result.created + result.closed,
      referenceMonth,
      partnership: result,
    };
  },
});

export const rejectPartnership = mutation({
  args: {
    token: v.string(),
    studentId: v.id("members"),
  },
  handler: async (ctx, args) => {
    const ctId = await getAuthCTId(ctx, args.token);
    const student = await ctx.db.get(args.studentId);
    if (!student || student.ctId !== ctId) {
      throw new Error("Aluno não encontrado.");
    }
    if (
      student.partnershipApprovalStatus !== "pending" &&
      student.partnershipApprovalStatus !== "approved"
    ) {
      throw new Error("Este aluno não está com parceria ativa ou pendente.");
    }

    const restoredFinal = student.monthlyAmount ?? 0;
    const restoredDiscount = 0;

    const now = new Date();
    const currentMonth = getCurrentReferenceMonth(now);

    await ctx.db.patch(student._id, {
      partnershipApprovalStatus: "rejected",
      discountAmount: restoredDiscount,
      finalAmount: restoredFinal,
      paymentStatus: restoredFinal === 0 ? "paid" : "pending",
      updatedAt: Date.now(),
    });

    const currentPayment = await ctx.db
      .query("payments")
      .withIndex("by_student_reference_month", (q) =>
        q.eq("studentId", args.studentId).eq("referenceMonth", currentMonth),
      )
      .first();

    if (currentPayment) {
      await ctx.db.patch(currentPayment._id, {
        expectedAmount: restoredFinal,
        status: restoredFinal === 0 ? "paid" : "pending",
        paidAmount: restoredFinal === 0 ? restoredFinal : 0,
        paidAt: restoredFinal === 0 ? now.toISOString() : undefined,
        notes: "Parceria removida — mensalidade restaurada.",
        updatedAt: Date.now(),
      });
    } else {
      const dueDay = Math.min(31, Math.max(1, Math.floor(student.dueDay ?? now.getDate())));
      const dueDate = buildMonthlyDueDate(currentMonth, dueDay);

      await ctx.db.insert("payments", {
        ctId,
        studentId: args.studentId,
        memberId: args.studentId,
        referenceMonth: currentMonth,
        type: "monthly",
        expectedAmount: restoredFinal,
        paidAmount: 0,
        dueDate,
        status: restoredFinal === 0 ? "paid" : "pending",
        paidAt: restoredFinal === 0 ? now.toISOString() : undefined,
        paymentMethod: restoredFinal === 0 ? "other" : undefined,
        notes: "Parceria removida — mensalidade restaurada.",
        createdAt: Date.now(),
        updatedAt: Date.now(),
      });
    }

    await ctx.db.insert("auditLogs", {
      action: "PARTNERSHIP_REJECTED",
      details: `Parceria rejeitada para o aluno ${student.name}.`,
      createdAt: Date.now(),
    });

    return { success: true };
  },
});