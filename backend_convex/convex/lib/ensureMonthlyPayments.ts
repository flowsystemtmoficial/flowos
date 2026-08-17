import type { MutationCtx } from "../_generated/server";
import type { Doc, Id } from "../_generated/dataModel";
import { isEligibleForMonthlyBilling, listBillableMembersForCt } from "./billableMembers";
import { isPaidCashAwaitingApprovalFlag } from "./cashPaymentApproval";
import { hasMemberRole } from "./memberTypes";
import { reconcileStudentPaymentStatus } from "./reconcileStudentStatus";
import {
  buildMonthlyDueDate,
  getNextReferenceMonth,
  resolveFirstMonthlyReferenceMonth,
} from "./referenceMonth";

export type MonthlyPaymentSkipReason =
  | "daily_plan"
  | "not_eligible"
  | "before_first_billable_month"
  | "already_exists";

/** Lógica pura de elegibilidade para criação de cobrança mensal (testável). */
export function resolveMonthlyPaymentCreationSkipReason(options: {
  student: Doc<"members">;
  planType?: "monthly" | "daily" | null;
  referenceMonth: string;
  firstBillableMonth: string;
  paymentExists: boolean;
}): MonthlyPaymentSkipReason | null {
  if (options.planType === "daily") {
    return "daily_plan";
  }
  if (!isEligibleForMonthlyBilling(options.student)) {
    return "not_eligible";
  }
  if (options.referenceMonth < options.firstBillableMonth) {
    return "before_first_billable_month";
  }
  if (options.paymentExists) {
    return "already_exists";
  }
  return null;
}

export const PARTNERSHIP_EXEMPT_NOTE = "Parceria — mensalidade isenta.";

function isActivePartnershipStudent(member: Doc<"members">): boolean {
  return (
    hasMemberRole(member.roles, "student") &&
    member.studentStatus === "active" &&
    (member.partnershipApprovalStatus === "pending" ||
      member.partnershipApprovalStatus === "approved")
  );
}

export function isPartnershipMonthlyMember(member: Doc<"members">): boolean {
  return isActivePartnershipStudent(member);
}

async function reconcilePaidCashApprovals(
  ctx: MutationCtx,
  student: Doc<"members">,
  now: number,
): Promise<boolean> {
  const payments = await ctx.db
    .query("payments")
    .withIndex("by_student", (q) => q.eq("studentId", student._id))
    .collect();

  let reconciled = false;
  for (const payment of payments) {
    if (!isPaidCashAwaitingApprovalFlag(payment)) continue;
    await ctx.db.patch(payment._id, {
      cashApprovalStatus: "approved",
      updatedAt: now,
    });
    reconciled = true;
  }

  return reconciled;
}

async function realignMisalignedFirstPayment(
  ctx: MutationCtx,
  student: Doc<"members">,
  now: number,
): Promise<boolean> {
  const dueDay = Math.min(31, Math.max(1, Math.floor(student.dueDay ?? 1)));
  const firstBillableMonth = resolveFirstMonthlyReferenceMonth(new Date(student.createdAt), dueDay);

  const allPayments = await ctx.db
    .query("payments")
    .withIndex("by_student", (q) => q.eq("studentId", student._id))
    .collect();

  const monthlyPayments = allPayments.filter((p) => p.type === "monthly");

  const misaligned = monthlyPayments.filter(
    (p) => (p.status === "pending" || p.status === "late") && p.referenceMonth < firstBillableMonth,
  );

  if (misaligned.length === 0) {
    return false;
  }

  const hasPaidPayment = monthlyPayments.some((p) => p.status === "paid");

  if (hasPaidPayment) {
    for (const payment of misaligned) {
      await ctx.db.delete(payment._id);
    }
    return true;
  }

  const targetExists = monthlyPayments.some((p) => p.referenceMonth === firstBillableMonth);

  let realigned = false;
  for (const payment of misaligned) {
    if (!targetExists && !realigned) {
      await ctx.db.patch(payment._id, {
        referenceMonth: firstBillableMonth,
        dueDate: buildMonthlyDueDate(firstBillableMonth, dueDay),
        status: "pending",
        updatedAt: now,
      });
      realigned = true;
    } else {
      await ctx.db.delete(payment._id);
    }
  }

  return realigned;
}

/** Cria ou fecha cobrança mensal isenta (paga) para um aluno de parceria. */
export async function ensurePartnershipMonthlyPaymentRecordForMember(
  ctx: MutationCtx,
  student: Doc<"members">,
  referenceMonth: string,
  now = Date.now(),
): Promise<{ created: boolean; closed: boolean; skipped: boolean }> {
  if (!isActivePartnershipStudent(student)) {
    return { created: false, closed: false, skipped: true };
  }

  const plan = student.planId ? await ctx.db.get(student.planId) : null;
  if (plan?.type === "daily") {
    return { created: false, closed: false, skipped: true };
  }

  const dueDay = Math.min(31, Math.max(1, Math.floor(student.dueDay ?? 1)));
  const firstBillableMonth = resolveFirstMonthlyReferenceMonth(new Date(student.createdAt), dueDay);

  if (referenceMonth < firstBillableMonth) {
    return { created: false, closed: false, skipped: true };
  }

  const allPayments = await ctx.db
    .query("payments")
    .withIndex("by_student", (q) => q.eq("studentId", student._id))
    .collect();

  const monthlyPayments = allPayments.filter((p) => p.type === "monthly");
  const existingMonths = monthlyPayments.map((p) => p.referenceMonth).sort();

  if (existingMonths.length > 0 && referenceMonth < existingMonths[0]!) {
    return { created: false, closed: false, skipped: true };
  }

  const existing = await ctx.db
    .query("payments")
    .withIndex("by_student_reference_month", (q) =>
      q.eq("studentId", student._id).eq("referenceMonth", referenceMonth),
    )
    .first();

  const paidAt = new Date(now).toISOString();

  if (existing) {
    const partnershipMethodFix =
      existing.paymentMethod !== "partnership" &&
      (existing.notes?.includes("Parceria") ||
        existing.expectedAmount === 0 ||
        existing.paidAmount === 0);

    if (existing.status === "pending" || existing.status === "late") {
      await ctx.db.patch(existing._id, {
        status: "paid",
        expectedAmount: 0,
        paidAmount: 0,
        paidAt,
        paymentMethod: "partnership",
        notes: PARTNERSHIP_EXEMPT_NOTE,
        updatedAt: now,
      });
      if (student.paymentStatus !== "paid") {
        await ctx.db.patch(student._id, {
          paymentStatus: "paid",
          updatedAt: now,
        });
      }
      return { created: false, closed: true, skipped: false };
    }

    if (partnershipMethodFix) {
      await ctx.db.patch(existing._id, {
        paymentMethod: "partnership",
        updatedAt: now,
      });
      return { created: false, closed: true, skipped: false };
    }

    return { created: false, closed: false, skipped: true };
  }

  await ctx.db.insert("payments", {
    ctId: student.ctId,
    studentId: student._id,
    memberId: student._id,
    referenceMonth,
    type: "monthly",
    expectedAmount: 0,
    paidAmount: 0,
    dueDate: buildMonthlyDueDate(referenceMonth, dueDay),
    status: "paid",
    paidAt,
    paymentMethod: "partnership",
    notes: PARTNERSHIP_EXEMPT_NOTE,
    createdAt: now,
    updatedAt: now,
  });

  if (student.paymentStatus !== "paid") {
    await ctx.db.patch(student._id, {
      paymentStatus: "paid",
      updatedAt: now,
    });
  }

  return { created: true, closed: false, skipped: false };
}

/** Cria ou fecha cobranças mensais isentas (pagas) para alunos de parceria. */
export async function ensurePartnershipMonthlyPaymentsForCt(
  ctx: MutationCtx,
  ctId: Id<"cts">,
  referenceMonth: string,
): Promise<{ created: number; closed: number; skipped: number }> {
  const members = await ctx.db
    .query("members")
    .withIndex("by_ct", (q) => q.eq("ctId", ctId))
    .collect();

  const partnershipStudents = members.filter(isActivePartnershipStudent);

  let created = 0;
  let closed = 0;
  let skipped = 0;
  const now = Date.now();

  for (const student of partnershipStudents) {
    const result = await ensurePartnershipMonthlyPaymentRecordForMember(
      ctx,
      student,
      referenceMonth,
      now,
    );
    if (result.created) {
      created++;
    } else if (result.closed) {
      closed++;
    } else {
      skipped++;
    }
  }

  return { created, closed, skipped };
}

/** Cria cobrança mensal pendente para um membro em uma competência, se elegível e inexistente. */
export async function ensureMonthlyPaymentRecordForMember(
  ctx: MutationCtx,
  student: Doc<"members">,
  referenceMonth: string,
  now = Date.now(),
): Promise<{ created: boolean; skipped: boolean }> {
  const plan = student.planId ? await ctx.db.get(student.planId) : null;
  const dueDay = Math.min(31, Math.max(1, Math.floor(student.dueDay ?? 1)));
  const firstBillableMonth = resolveFirstMonthlyReferenceMonth(new Date(student.createdAt), dueDay);

  const allPayments = await ctx.db
    .query("payments")
    .withIndex("by_student", (q) => q.eq("studentId", student._id))
    .collect();

  const monthlyPayments = allPayments.filter((p) => p.type === "monthly");
  const existingMonths = monthlyPayments.map((p) => p.referenceMonth).sort();

  if (existingMonths.length > 0 && referenceMonth < existingMonths[0]!) {
    return { created: false, skipped: true };
  }

  const existing = await ctx.db
    .query("payments")
    .withIndex("by_student_reference_month", (q) =>
      q.eq("studentId", student._id).eq("referenceMonth", referenceMonth),
    )
    .first();

  const skipReason = resolveMonthlyPaymentCreationSkipReason({
    student,
    planType: plan?.type ?? null,
    referenceMonth,
    firstBillableMonth,
    paymentExists: existing !== null,
  });

  if (skipReason) {
    return { created: false, skipped: true };
  }

  await ctx.db.insert("payments", {
    ctId: student.ctId,
    studentId: student._id,
    memberId: student._id,
    referenceMonth,
    type: "monthly",
    expectedAmount: student.finalAmount ?? 0,
    paidAmount: 0,
    dueDate: buildMonthlyDueDate(referenceMonth, dueDay),
    status: "pending",
    createdAt: now,
    updatedAt: now,
  });

  return { created: true, skipped: false };
}

/** Após pagar uma competência, garante a cobrança pendente do mês seguinte. */
export async function ensureMonthlyPaymentForMember(
  ctx: MutationCtx,
  student: Doc<"members">,
  paidReferenceMonth: string,
): Promise<{ created: boolean; nextReferenceMonth: string }> {
  const nextReferenceMonth = getNextReferenceMonth(paidReferenceMonth);

  if (isActivePartnershipStudent(student)) {
    const result = await ensurePartnershipMonthlyPaymentRecordForMember(
      ctx,
      student,
      nextReferenceMonth,
    );
    return {
      created: result.created || result.closed,
      nextReferenceMonth,
    };
  }

  const result = await ensureMonthlyPaymentRecordForMember(ctx, student, nextReferenceMonth);
  return { created: result.created, nextReferenceMonth };
}

/**
 * Para cada mensalidade paga, garante a cobrança do mês seguinte (backfill idempotente).
 */
export async function backfillNextMonthlyPaymentsForMember(
  ctx: MutationCtx,
  memberId: Id<"members">,
): Promise<{ created: number; skipped: number; createdMonths: string[] }> {
  const member = await ctx.db.get(memberId);
  if (!member) {
    throw new Error("Membro não encontrado");
  }

  const plan = member.planId ? await ctx.db.get(member.planId) : null;
  if (plan?.type === "daily") {
    return { created: 0, skipped: 0, createdMonths: [] };
  }

  const payments = await ctx.db
    .query("payments")
    .withIndex("by_student", (q) => q.eq("studentId", memberId))
    .collect();

  const paidReferenceMonths = [
    ...new Set(
      payments
        .filter((p) => p.type === "monthly" && p.status === "paid" && !p.packId)
        .map((p) => p.referenceMonth),
    ),
  ].sort();

  if (paidReferenceMonths.length === 0) {
    throw new Error("Nenhuma mensalidade paga encontrada para gerar a próxima cobrança.");
  }

  let created = 0;
  let skipped = 0;
  const createdMonths: string[] = [];

  for (const referenceMonth of paidReferenceMonths) {
    const student = await ctx.db.get(memberId);
    if (!student) break;

    const result = await ensureMonthlyPaymentForMember(ctx, student, referenceMonth);
    if (result.created) {
      created++;
      createdMonths.push(result.nextReferenceMonth);
    } else {
      skipped++;
    }
  }

  return { created, skipped, createdMonths };
}

/** Cria cobranças mensais pendentes idempotentes para membros faturáveis sem registro no mês. */
export async function ensureMonthlyPaymentsForCt(
  ctx: MutationCtx,
  ctId: Id<"cts">,
  referenceMonth: string,
): Promise<{
  created: number;
  skipped: number;
  realigned: number;
  cashReconciled: number;
  partnership: { created: number; closed: number; skipped: number };
}> {
  const students = await listBillableMembersForCt(ctx, ctId);

  let created = 0;
  let skipped = 0;
  let realigned = 0;
  let cashReconciled = 0;
  const now = Date.now();

  for (const student of students) {
    const plan = student.planId ? await ctx.db.get(student.planId) : null;
    if (plan?.type === "daily") {
      skipped++;
      continue;
    }

    if (await reconcilePaidCashApprovals(ctx, student, now)) {
      cashReconciled++;
    }

    if (await realignMisalignedFirstPayment(ctx, student, now)) {
      realigned++;
    }

    const result = await ensureMonthlyPaymentRecordForMember(ctx, student, referenceMonth, now);
    if (result.created) {
      created++;
    } else {
      skipped++;
    }

    await reconcileStudentPaymentStatus(ctx, student._id);
  }

  const partnership = await ensurePartnershipMonthlyPaymentsForCt(ctx, ctId, referenceMonth);

  return { created, skipped, realigned, cashReconciled, partnership };
}
