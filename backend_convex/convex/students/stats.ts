import { v } from "convex/values";


import {
  query,
  type MutationCtx,
} from "../_generated/server";


import { getAuthAdminCTId } from "../utils";



import { paymentCountsTowardReceivables } from "../lib/paymentReceivables";


import { loadBillableFinanceContext, sumBillableReceivedRevenue } from "../lib/billableFinance";

import type { Id } from "../_generated/dataModel";




import {
  getCurrentReferenceMonth,
  getPreviousReferenceMonth,
} from "../lib/referenceMonth";

import { getPaymentDisplayStatus } from "../lib/paymentDisplayStatus";

import {
  sumLateMonthlyReceivables,
  loadCurrentMonthPaymentSlice,
  loadLateMonthlyByStudentForCt,
  loadOpenPaymentsForCt,
  loadPendingMonthlyStudentsForInbox,
} from "../lib/lateMonthlyPayments";


import { enrichStudentWithAvatar } from "../lib/studentAvatar";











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



export const countByCT = query({
  args: {
    token: v.string(),
  },
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTId(ctx, args.token);
    const students = await ctx.db
      .query("members")
      .withIndex("by_ct", (q) => q.eq("ctId", ctId))
      .collect();
    return students.length;
  },
});

export const countPendingCashApprovals = query({
  args: {
    token: v.string(),
    referenceMonth: v.string(),
  },
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTId(ctx, args.token);
    const monthPayments = await ctx.db
      .query("payments")
      .withIndex("by_ct_reference_month", (q) =>
        q.eq("ctId", ctId).eq("referenceMonth", args.referenceMonth),
      )
      .collect();
    return monthPayments.filter((p) => p.cashApprovalStatus === "pending").length;
  },
});

export const getMonthRolloverHint = query({
  args: {
    token: v.string(),
    referenceMonth: v.string(),
  },
  handler: async (ctx, args) => {
    const ctId = await getAuthAdminCTId(ctx, args.token);
    const previousMonth = getPreviousReferenceMonth(args.referenceMonth);

    const [currentPayments, previousPayments, students] = await Promise.all([
      ctx.db
        .query("payments")
        .withIndex("by_ct_reference_month", (q) =>
          q.eq("ctId", ctId).eq("referenceMonth", args.referenceMonth),
        )
        .collect(),
      ctx.db
        .query("payments")
        .withIndex("by_ct_reference_month", (q) =>
          q.eq("ctId", ctId).eq("referenceMonth", previousMonth),
        )
        .collect(),
      ctx.db
        .query("members")
        .withIndex("by_ct_student_status", (q) => q.eq("ctId", ctId).eq("studentStatus", "active"))
        .collect(),
    ]);

    const currentByStudent = new Map(
      currentPayments.filter((p) => p.studentId).map((p) => [p.studentId!, p] as const),
    );
    const previousPaidStudents = new Set(
      previousPayments
        .filter((p) => p.studentId && p.status === "paid" && p.type === "monthly")
        .map((p) => p.studentId!),
    );

    let rolloverCount = 0;
    for (const student of students) {
      if (
        student.partnershipApprovalStatus === "pending" ||
        student.partnershipApprovalStatus === "approved"
      ) {
        continue;
      }
      if (!previousPaidStudents.has(student._id)) continue;

      const current = currentByStudent.get(student._id);
      if (!current || current.status !== "paid") {
        rolloverCount++;
      }
    }

    return {
      showBanner: rolloverCount > 0,
      rolloverCount,
      referenceMonth: args.referenceMonth,
      previousMonth,
    };
  },
});

export const getDashboardStats = query({
  args: {
    token: v.optional(v.string()),
    referenceMonth: v.string(),
  },
  handler: async (ctx, args) => {
    if (!args.token) return null;
    const ctId = await getAuthAdminCTId(ctx, args.token);
    const referenceMonth = args.referenceMonth;

    const [activeStudents, financeSnapshot, categories, billableFinance] = await Promise.all([
      ctx.db
        .query("members")
        .withIndex("by_ct_student_status", (q) => q.eq("ctId", ctId).eq("studentStatus", "active"))
        .collect(),
      ctx.db
        .query("ctFinanceSnapshots")
        .withIndex("by_ct_month", (q) => q.eq("ctId", ctId).eq("referenceMonth", referenceMonth))
        .unique(),
      ctx.db
        .query("categories")
        .withIndex("by_ct_active", (q) => q.eq("ctId", ctId).eq("active", true))
        .collect(),
      loadBillableFinanceContext(ctx, ctId),
    ]);

    const expectedRevenue = financeSnapshot?.expectedRevenue ?? billableFinance.expectedRevenue;

    const [{ currentMonthPayments }, { pendingByStudent, lateByStudent }] = await Promise.all([
      loadCurrentMonthPaymentSlice(ctx, ctId, referenceMonth),
      loadPendingMonthlyStudentsForInbox(ctx, ctId, referenceMonth),
    ]);

    const { billableMemberById } = billableFinance;
    const countsTowardReceivables = (p: { studentId?: Id<"members">; expectedAmount: number }) =>
      paymentCountsTowardReceivables(p, billableMemberById);

    const receivedRevenue = sumBillableReceivedRevenue(currentMonthPayments, billableMemberById);

    const pendingRevenue = currentMonthPayments
      .filter((p) => getPaymentDisplayStatus(p) === "pending" && countsTowardReceivables(p))
      .reduce((acc, p) => acc + p.expectedAmount, 0);

    const monthlyLateRevenue =
      financeSnapshot?.lateRevenue ??
      [...lateByStudent.values()].reduce((acc, p) => acc + p.expectedAmount, 0);
    const lateStudentIds = [...lateByStudent.keys()];

    const pendingCashApprovals = currentMonthPayments.filter(
      (p) =>
        p.cashApprovalStatus === "pending" && (!p.studentId || !lateByStudent.has(p.studentId)),
    ).length;

    const cancelledRevenue = currentMonthPayments
      .filter((p) => p.status === "cancelled")
      .reduce((acc, p) => acc + p.expectedAmount, 0);

    const studentsWithDiscount = activeStudents.filter((s) => (s.discountAmount ?? 0) > 0).length;

    const billableMemberByIdMap = billableMemberById;
    const overdueStudents = await Promise.all(
      lateStudentIds.slice(0, 10).map(async (memberId) => {
        const member = billableMemberByIdMap.get(memberId);
        if (!member) return null;
        return enrichStudentWithAvatar(ctx, member);
      }),
    );

    const studentsByModalityMap = new Map<string, number>();
    let studentsWithoutCategory = 0;

    activeStudents.forEach((student) => {
      if (!student.categoryId) {
        studentsWithoutCategory++;
        return;
      }

      const cat = categories.find((c) => c._id === student.categoryId);
      if (!cat) {
        studentsWithoutCategory++;
        return;
      }

      if (cat.modalities && cat.modalities.length > 0) {
        cat.modalities.forEach((modality) => {
          const current = studentsByModalityMap.get(modality) ?? 0;
          studentsByModalityMap.set(modality, current + 1);
        });
      } else {
        // Fallback to category name if no modalities array is defined
        // This naturally groups multiple classes with the exact same name
        const current = studentsByModalityMap.get(cat.name) ?? 0;
        studentsByModalityMap.set(cat.name, current + 1);
      }
    });

    const studentsByCategory = Array.from(studentsByModalityMap.entries()).map(
      ([categoryName, count]) => ({
        categoryId: categoryName, // Use the name as ID for frontend key if needed
        categoryName,
        count,
      })
    );
      
    if (studentsWithoutCategory > 0) {
      studentsByCategory.push({ categoryId: "none", categoryName: "Sem Modalidade", count: studentsWithoutCategory } as any);
    }
    
    // Sort by count descending
    studentsByCategory.sort((a, b) => b.count - a.count);

    let paymentsGenerated = 0;
    let paymentsPaidOnTime = 0;
    let paymentsPaidLate = 0;
    let paymentsPending = 0;
    let paymentsLate = 0;

    for (const p of currentMonthPayments) {
      if (p.status === "cancelled") continue;
      
      paymentsGenerated++;
      const displayStatus = getPaymentDisplayStatus(p);
      
      if (displayStatus === "paid") {
        const paidStr = p.paidAt ? p.paidAt.split("T")[0] : "";
        const dueStr = p.dueDate ? p.dueDate.split("T")[0] : "";
        if (paidStr && dueStr && paidStr <= dueStr) {
          paymentsPaidOnTime++;
        } else {
          paymentsPaidLate++;
        }
      } else if (displayStatus === "late") {
        paymentsLate++;
      } else {
        paymentsPending++;
      }
    }

    const paymentFunnel = {
      generated: paymentsGenerated,
      paidOnTime: paymentsPaidOnTime,
      paidLate: paymentsPaidLate,
      pending: paymentsPending,
      late: paymentsLate,
    };

    return {
      activeStudents: activeStudents.length,
      expectedRevenue,
      receivedRevenue,
      lateRevenue: monthlyLateRevenue,
      pendingRevenue,
      cancelledRevenue,
      lateStudents: lateStudentIds.length,
      pendingStudents: pendingByStudent.size,
      pendingCashApprovals,
      studentsWithDiscount,
      activeCategories: categories.length,
      overdueStudents: overdueStudents.filter((s): s is NonNullable<typeof s> => s !== null),
      studentsByCategory,
      paymentFunnel,
    };
  },
});

export const getSidebarFinanceSummary = query({
  args: { token: v.optional(v.string()) },
  handler: async (ctx, args) => {
    if (!args.token) return null;
    const ctId = await getAuthAdminCTId(ctx, args.token);
    const referenceMonth = getCurrentReferenceMonth(new Date());

    const snapshot = await ctx.db
      .query("ctFinanceSnapshots")
      .withIndex("by_ct_month", (q) => q.eq("ctId", ctId).eq("referenceMonth", referenceMonth))
      .unique();

    if (snapshot) {
      return {
        expectedRevenue: snapshot.expectedRevenue,
        lateRevenue: snapshot.lateRevenue,
      };
    }

    const { billableMemberIds, expectedRevenue } = await loadBillableFinanceContext(ctx, ctId);

    const openPayments = await loadOpenPaymentsForCt(ctx, ctId);
    const lateRevenue = sumLateMonthlyReceivables(openPayments, billableMemberIds);

    return { expectedRevenue, lateRevenue };
  },
});

export const getLateStats = query({
  args: { token: v.optional(v.string()) },
  handler: async (ctx, args) => {
    if (!args.token) return null;
    const ctId = await getAuthAdminCTId(ctx, args.token);

    const { billableMemberIds } = await loadBillableFinanceContext(ctx, ctId);

    const lateByStudent = await loadLateMonthlyByStudentForCt(ctx, ctId, billableMemberIds);

    const totalLateAmount = [...lateByStudent.values()].reduce(
      (acc, p) => acc + p.expectedAmount,
      0,
    );

    const pendingCharges = await ctx.db
      .query("charges")
      .withIndex("by_ct_status", (q) => q.eq("ctId", ctId).eq("status", "not_sent"))
      .collect();

    return {
      totalLateAmount,
      lateStudentsCount: lateByStudent.size,
      pendingChargesCount: pendingCharges.length,
      averageLateDays: 0,
    };
  },
});