import type { Doc, Id } from "../_generated/dataModel";
import type { MutationCtx, QueryCtx } from "../_generated/server";
import { hasMemberRole } from "./memberTypes";
import { buildMonthlyDueDate, getCurrentReferenceMonth } from "./referenceMonth";

type BillableCtx = QueryCtx | MutationCtx;

export async function getDefaultMonthlyPlanForCt(ctx: BillableCtx, ctId: Id<"cts">) {
  const plans = await ctx.db
    .query("plans")
    .withIndex("by_ct", (q) => q.eq("ctId", ctId))
    .collect();

  return (
    plans.find((p) => p.type === "monthly" && p.active !== false) ??
    plans.find((p) => p.type === "monthly") ??
    null
  );
}

/** Admin + instrutor (ex.: dono da academia) — isento de mensalidade. */
export function isAdminInstructorExempt(member: Doc<"members">): boolean {
  return hasMemberRole(member.roles, "admin") && hasMemberRole(member.roles, "instructor");
}

/** Membro com billing já configurado via papel de aluno. */
export function hasStudentBilling(member: Doc<"members">): boolean {
  return hasMemberRole(member.roles, "student") && member.studentStatus === "active";
}

/** Instrutor puro elegível para mensalidade (sem billing de aluno). */
export function isPureInstructorBillable(member: Doc<"members">): boolean {
  if (!hasMemberRole(member.roles, "instructor")) return false;
  if (hasStudentBilling(member)) return false;
  return member.instructorStatus === "active" && member.planId !== undefined;
}

export function isEligibleForMonthlyBilling(member: Doc<"members">): boolean {
  if (isAdminInstructorExempt(member)) {
    return false;
  }

  if (
    member.partnershipApprovalStatus === "pending" ||
    member.partnershipApprovalStatus === "approved"
  ) {
    return false;
  }

  if (hasStudentBilling(member)) return true;
  return isPureInstructorBillable(member);
}

export async function listBillableMembersForCt(
  ctx: BillableCtx,
  ctId: Id<"cts">,
): Promise<Doc<"members">[]> {
  const [activeStudents, activeInstructors] = await Promise.all([
    ctx.db
      .query("members")
      .withIndex("by_ct_student_status", (q) =>
        q.eq("ctId", ctId).eq("studentStatus", "active"),
      )
      .collect(),
    ctx.db
      .query("members")
      .withIndex("by_ct_instructor_status", (q) =>
        q.eq("ctId", ctId).eq("instructorStatus", "active"),
      )
      .collect(),
  ]);

  const combined = [...activeStudents, ...activeInstructors];
  const uniqueMembers = Array.from(
    new Map(combined.map((m) => [m._id, m])).values(),
  );

  return uniqueMembers.filter(isEligibleForMonthlyBilling);
}

export function buildBillableMemberMap(members: Doc<"members">[]) {
  return new Map(members.filter(isEligibleForMonthlyBilling).map((m) => [m._id, m] as const));
}

export type SetupMemberBillingOptions = {
  dueDay?: number;
  skipFirstPayment?: boolean;
};

/** Configura plano e cria 1ª cobrança mensal se ainda não existir. */
export async function setupMemberBilling(
  ctx: MutationCtx,
  memberId: Id<"members">,
  planId: Id<"plans">,
  options?: SetupMemberBillingOptions,
): Promise<void> {
  const member = await ctx.db.get(memberId);
  if (!member) throw new Error("Membro não encontrado.");

  if (isAdminInstructorExempt(member)) {
    return;
  }

  const plan = await ctx.db.get(planId);
  if (!plan || plan.ctId !== member.ctId) {
    throw new Error("Plano inválido para esta academia.");
  }
  if (plan.type === "daily") {
    throw new Error("Instrutores devem usar plano mensal.");
  }

  const now = Date.now();
  const dueDay = Math.min(
    31,
    Math.max(1, Math.floor(options?.dueDay ?? member.dueDay ?? new Date(now).getDate())),
  );
  const monthlyAmount = plan.amount;

  await ctx.db.patch(memberId, {
    planId,
    monthlyAmount,
    discountAmount: member.discountAmount ?? 0,
    finalAmount: Math.max(0, monthlyAmount - (member.discountAmount ?? 0)),
    dueDay,
    paymentStatus: member.paymentStatus ?? "pending",
    updatedAt: now,
  });

  if (options?.skipFirstPayment) return;

  const referenceMonth = getCurrentReferenceMonth(new Date(now));
  const existing = await ctx.db
    .query("payments")
    .withIndex("by_student_reference_month", (q) =>
      q.eq("studentId", memberId).eq("referenceMonth", referenceMonth),
    )
    .first();

  if (existing) return;

  const dueDate = buildMonthlyDueDate(referenceMonth, dueDay);
  const finalAmount = Math.max(0, monthlyAmount - (member.discountAmount ?? 0));

  await ctx.db.insert("payments", {
    ctId: member.ctId,
    studentId: memberId,
    memberId,
    referenceMonth,
    type: "monthly",
    expectedAmount: finalAmount,
    paidAmount: 0,
    dueDate,
    status: "pending",
    createdAt: now,
    updatedAt: now,
  });
}

const ADMIN_INSTRUCTOR_EXEMPT_NOTE = "Administrador/instrutor — isento de mensalidade.";

/** Encerra cobranças abertas e remove campos financeiros de admin+instrutor. */
export async function clearAdminInstructorBilling(
  ctx: MutationCtx,
  memberId: Id<"members">,
): Promise<{ closedPayments: number }> {
  const member = await ctx.db.get(memberId);
  if (!member || !isAdminInstructorExempt(member)) {
    return { closedPayments: 0 };
  }

  const now = Date.now();
  const paidAt = new Date().toISOString();
  const payments = await ctx.db
    .query("payments")
    .withIndex("by_student", (q) => q.eq("studentId", memberId))
    .collect();

  let closedPayments = 0;
  for (const payment of payments) {
    if (payment.type !== "monthly") continue;
    if (payment.status !== "pending" && payment.status !== "late") continue;
    await ctx.db.patch(payment._id, {
      status: "paid",
      expectedAmount: 0,
      paidAmount: 0,
      paidAt,
      paymentMethod: payment.paymentMethod ?? "other",
      notes: ADMIN_INSTRUCTOR_EXEMPT_NOTE,
      updatedAt: now,
    });
    closedPayments++;
  }

  await ctx.db.patch(memberId, {
    planId: undefined,
    monthlyAmount: undefined,
    discountAmount: undefined,
    finalAmount: undefined,
    dueDay: undefined,
    paymentStatus: undefined,
    updatedAt: now,
  });

  return { closedPayments };
}

/** Aplica plano padrão + billing se o instrutor ainda não tem plano. */
export async function ensureInstructorBilling(
  ctx: MutationCtx,
  memberId: Id<"members">,
  planId?: Id<"plans">,
  options?: SetupMemberBillingOptions,
): Promise<{ applied: boolean; planId?: Id<"plans"> }> {
  const member = await ctx.db.get(memberId);
  if (!member || !hasMemberRole(member.roles, "instructor")) {
    throw new Error("Instrutor não encontrado.");
  }

  if (isAdminInstructorExempt(member)) {
    return { applied: false };
  }

  if (hasStudentBilling(member) || member.planId) {
    return { applied: false };
  }

  const resolvedPlanId = planId ?? (await getDefaultMonthlyPlanForCt(ctx, member.ctId))?._id;
  if (!resolvedPlanId) {
    throw new Error("Nenhum plano mensal configurado nesta academia.");
  }

  await setupMemberBilling(ctx, memberId, resolvedPlanId, options);
  return { applied: true, planId: resolvedPlanId };
}
