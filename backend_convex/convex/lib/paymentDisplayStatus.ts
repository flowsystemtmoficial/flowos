import { getCalendarDayInTimeZone, getPreviousReferenceMonth } from "./referenceMonth";
import { getCalendarDateISO, isLateByDueDate, normalizeCalendarDateIso } from "./calendarDate";

export type PaymentDisplayStatus = "paid" | "pending" | "late";

export { LATE_GRACE_DAYS } from "./calendarDate";

export function isCashPendingApproval(payment?: {
  paymentMethod?: string;
  cashApprovalStatus?: string;
}): boolean {
  return payment?.paymentMethod === "cash" && payment.cashApprovalStatus === "pending";
}

export function hasSubmittedPaymentProof(payment?: { paymentProofStorageId?: string }): boolean {
  return Boolean(payment?.paymentProofStorageId);
}

export function getPaymentDisplayStatus(
  payment: {
    status: string;
    dueDate: string;
    paymentMethod?: string;
    cashApprovalStatus?: string;
    paymentProofStorageId?: string;
  },
  now: Date = new Date(),
  options?: { includeDueTodayAsPending?: boolean },
): PaymentDisplayStatus {
  if (payment.status === "paid") return "paid";
  // Faturas canceladas são tratadas como neutras (não cobradas).
  if (payment.status === "cancelled") return "paid";

  const dueIso = normalizeCalendarDateIso(payment.dueDate);
  const todayIso = getCalendarDateISO(now);

  if (todayIso < dueIso || (todayIso === dueIso && !options?.includeDueTodayAsPending)) {
    return "paid";
  }

  if (isCashPendingApproval(payment)) {
    const dueIso = normalizeCalendarDateIso(payment.dueDate);
    if (isLateByDueDate(dueIso, now)) return "late";
    return "pending";
  }
  if (hasSubmittedPaymentProof(payment)) {
    const dueIso = normalizeCalendarDateIso(payment.dueDate);
    if (isLateByDueDate(dueIso, now)) return "late";
    return "pending";
  }
  if (isLateByDueDate(dueIso, now)) return "late";
  return "pending";
}

/**
 * Exibição na lista: aplica vencimento por dueDate e carência até o dueDay
 * quando o mês anterior foi pago e o mês atual ainda não tem cobrança quitada.
 */
export function resolveMonthlyListPaymentStatus(args: {
  referenceMonth: string;
  dueDay: number;
  currentMonthPayment?: { status: string; dueDate: string };
  previousMonthPayment?: { status: string };
  now?: Date;
}): PaymentDisplayStatus {
  const now = args.now ?? new Date();
  const dueDay = Math.min(31, Math.max(1, Math.floor(args.dueDay || 1)));
  const current = args.currentMonthPayment;

  if (current) {
    return getPaymentDisplayStatus(current, now);
  }

  const prevPaid = args.previousMonthPayment?.status === "paid";
  const todayDay = getCalendarDayInTimeZone(now);
  if (prevPaid && todayDay <= dueDay) {
    return "paid";
  }

  return "pending";
}

export function previousMonthFor(referenceMonth: string): string {
  return getPreviousReferenceMonth(referenceMonth);
}
