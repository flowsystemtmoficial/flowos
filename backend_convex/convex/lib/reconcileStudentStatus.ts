import type { MutationCtx } from "../_generated/server";
import type { Id } from "../_generated/dataModel";
import { getCurrentReferenceMonth } from "./referenceMonth";
import { getCalendarDateISO } from "./calendarDate";
import { getPaymentDisplayStatus } from "./paymentDisplayStatus";

export async function reconcileStudentPaymentStatus(ctx: MutationCtx, studentId: Id<"members">) {
  const student = await ctx.db.get(studentId);
  if (!student) return;

  const allPayments = await ctx.db
    .query("payments")
    .withIndex("by_student", (q) => q.eq("studentId", studentId))
    .collect();

  const plan = student.planId ? await ctx.db.get(student.planId) : null;
  const planType = plan?.type ?? "monthly";
  const referenceMonth = getCurrentReferenceMonth();
  const today = getCalendarDateISO();

  let paymentStatus: "paid" | "pending" | "late" | "cancelled_month" = "paid";

  // Pagamentos cancelados não contam para o status financeiro do aluno.
  const activePayments = allPayments.filter((p) => p.status !== "cancelled");

  if (activePayments.length === 0) {
    // Sem pagamentos ativos — verificar se há fatura cancelada neste mês.
    const hasCancelledThisMonth = allPayments.some(
      (p) => p.status === "cancelled" && p.referenceMonth === referenceMonth,
    );
    paymentStatus = hasCancelledThisMonth ? "cancelled_month" : "pending";
  } else if (activePayments.some((p) => getPaymentDisplayStatus(p) === "late")) {
    paymentStatus = "late";
  } else {
    const boundary = planType === "daily" ? today : referenceMonth;
    const hasUnpaidDue = activePayments.some(
      (p) => p.referenceMonth <= boundary && getPaymentDisplayStatus(p) === "pending",
    );

    if (hasUnpaidDue) {
      paymentStatus = "pending";
    } else {
      // Pagamentos ativos estão todos em dia — checar se há fatura cancelada neste mês.
      const hasCancelledThisMonth = allPayments.some(
        (p) => p.status === "cancelled" && p.referenceMonth === referenceMonth,
      );
      paymentStatus = hasCancelledThisMonth ? "cancelled_month" : "paid";
    }
  }

  await ctx.db.patch(studentId, {
    paymentStatus,
    updatedAt: Date.now(),
  });
}
