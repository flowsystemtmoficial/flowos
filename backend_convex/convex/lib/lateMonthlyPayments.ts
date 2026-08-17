import type { QueryCtx } from "../_generated/server";
import type { Doc, Id } from "../_generated/dataModel";
import { getPaymentDisplayStatus } from "./paymentDisplayStatus";
import { resolveMemberFk } from "./memberHelpers";
import { shiftReferenceMonth } from "./financialReport";
import { loadBillableFinanceContext } from "./billableFinance";
import { paymentCountsTowardReceivables } from "./paymentReceivables";
import { paymentNeedsAdminConfirmation } from "./paymentInbox";

type PaymentRow = Doc<"payments">;

/** Pagamentos em aberto (late + pending) via índice — evita full scan em `payments` por CT. */
export async function loadOpenPaymentsForCt(ctx: QueryCtx, ctId: Id<"cts">): Promise<PaymentRow[]> {
  const [lateRows, pendingRows] = await Promise.all([
    ctx.db
      .query("payments")
      .withIndex("by_ct_status", (q) => q.eq("ctId", ctId).eq("status", "late"))
      .collect(),
    ctx.db
      .query("payments")
      .withIndex("by_ct_status", (q) => q.eq("ctId", ctId).eq("status", "pending"))
      .collect(),
  ]);
  return [...lateRows, ...pendingRows];
}

export async function loadLateMonthlyByStudentForCt(
  ctx: QueryCtx,
  ctId: Id<"cts">,
  activeStudentIds?: Set<Id<"members">>,
) {
  const openPayments = await loadOpenPaymentsForCt(ctx, ctId);
  return collectOldestLateMonthlyByStudent(openPayments, activeStudentIds);
}

/** Mensalidades do mês + diárias com `referenceMonth` no intervalo do mês (YYYY-MM). */
export async function loadCurrentMonthPaymentSlice(
  ctx: QueryCtx,
  ctId: Id<"cts">,
  referenceMonth: string,
) {
  const dailyRangeStart = `${referenceMonth}-`;
  const dailyRangeEnd = `${shiftReferenceMonth(referenceMonth, 1)}-`;

  const [monthlyPayments, dailyPayments] = await Promise.all([
    ctx.db
      .query("payments")
      .withIndex("by_ct_reference_month", (q) =>
        q.eq("ctId", ctId).eq("referenceMonth", referenceMonth),
      )
      .collect(),
    ctx.db
      .query("payments")
      .withIndex("by_ct_type_reference_month", (q) =>
        q
          .eq("ctId", ctId)
          .eq("type", "daily")
          .gte("referenceMonth", dailyRangeStart)
          .lt("referenceMonth", dailyRangeEnd),
      )
      .collect(),
  ]);

  return {
    monthlyPayments,
    dailyPayments,
    currentMonthPayments: [...monthlyPayments, ...dailyPayments],
  };
}

/** Cobrança mensal em atraso mais antiga por aluno (mesma regra da página Inadimplentes). */
export function collectOldestLateMonthlyByStudent(
  openPayments: PaymentRow[],
  activeStudentIds?: Set<Id<"members">>,
): Map<Id<"members">, PaymentRow> {
  const lateByStudent = new Map<Id<"members">, PaymentRow>();

  for (const payment of openPayments) {
    const memberId = resolveMemberFk(payment);
    if (!memberId) continue;
    if (activeStudentIds && !activeStudentIds.has(memberId)) continue;
    if (payment.status === "paid") continue;
    if (payment.type !== "monthly") continue;
    if (getPaymentDisplayStatus(payment) !== "late") continue;

    const existing = lateByStudent.get(memberId);
    if (!existing || payment.referenceMonth.localeCompare(existing.referenceMonth) < 0) {
      lateByStudent.set(memberId, payment);
    }
  }

  return lateByStudent;
}

export function sumLateMonthlyReceivables(
  openPayments: PaymentRow[],
  activeStudentIds?: Set<Id<"members">>,
): number {
  const lateByStudent = collectOldestLateMonthlyByStudent(openPayments, activeStudentIds);
  return [...lateByStudent.values()].reduce((acc, p) => acc + p.expectedAmount, 0);
}

export function collectCurrentPendingMonthlyByStudent(
  openPayments: PaymentRow[],
  referenceMonth: string,
  activeStudentIds?: Set<Id<"members">>,
  options?: { includeDueTodayAsPending?: boolean },
): Map<Id<"members">, PaymentRow> {
  const pendingByStudent = new Map<Id<"members">, PaymentRow>();

  for (const payment of openPayments) {
    const memberId = resolveMemberFk(payment);
    if (!memberId) continue;
    if (activeStudentIds && !activeStudentIds.has(memberId)) continue;
    if (payment.status === "paid") continue;
    if (payment.type !== "monthly") continue;
    if (payment.referenceMonth !== referenceMonth) continue;
    if (getPaymentDisplayStatus(payment, new Date(), options) !== "pending") continue;

    pendingByStudent.set(memberId, payment);
  }

  return pendingByStudent;
}

/** Mensalidades pendentes (dentro do prazo) do mês — mesma regra da caixa de ação / dashboard. */
export function collectPendingMonthlyStudentsForInbox(args: {
  monthlyPayments: PaymentRow[];
  activeStudentIds: Set<Id<"members">>;
  lateByStudent: Map<Id<"members">, PaymentRow>;
  activeStudentById: Map<Id<"members">, Doc<"members">>;
}): Map<Id<"members">, PaymentRow> {
  const pendingByStudent = new Map<Id<"members">, PaymentRow>();

  for (const payment of args.monthlyPayments) {
    if (payment.type !== "monthly") continue;
    const memberId = resolveMemberFk(payment);
    if (!memberId) continue;
    if (!args.activeStudentIds.has(memberId)) continue;
    if (args.lateByStudent.has(memberId)) continue;
    if (getPaymentDisplayStatus(payment) !== "pending") continue;
    if (!paymentCountsTowardReceivables(payment, args.activeStudentById)) continue;

    pendingByStudent.set(memberId, payment);
  }

  return pendingByStudent;
}

export async function loadPendingMonthlyStudentsForInbox(
  ctx: QueryCtx,
  ctId: Id<"cts">,
  referenceMonth: string,
) {
  const { billableMembers, billableMemberIds, billableMemberById } =
    await loadBillableFinanceContext(ctx, ctId);

  const [{ monthlyPayments }, lateByStudent] = await Promise.all([
    loadCurrentMonthPaymentSlice(ctx, ctId, referenceMonth),
    loadLateMonthlyByStudentForCt(ctx, ctId, billableMemberIds),
  ]);

  const pendingByStudent = collectPendingMonthlyStudentsForInbox({
    monthlyPayments,
    activeStudentIds: billableMemberIds,
    lateByStudent,
    activeStudentById: billableMemberById,
  });

  const confirmationPendingByStudent = new Map<Id<"members">, PaymentRow>();
  for (const [memberId, payment] of pendingByStudent) {
    const studentPayments = await ctx.db
      .query("payments")
      .withIndex("by_student", (q) => q.eq("studentId", memberId))
      .collect();

    if (paymentNeedsAdminConfirmation(payment, studentPayments)) {
      confirmationPendingByStudent.set(memberId, payment);
    }
  }

  return {
    pendingByStudent: confirmationPendingByStudent,
    activeStudents: billableMembers,
    activeStudentById: billableMemberById,
    lateByStudent,
  };
}
