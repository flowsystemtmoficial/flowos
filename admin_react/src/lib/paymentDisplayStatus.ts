import {
  calendarDaysPastDue,
  getCalendarDateISO,
  isLateByDueDate,
  LATE_GRACE_DAYS,
  normalizeCalendarDateIso,
} from "@/lib/calendar-date";

export type PaymentDisplayStatus = "paid" | "pending" | "late";

export { LATE_GRACE_DAYS, calendarDaysPastDue };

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
): PaymentDisplayStatus {
  if (payment.status === "paid") return "paid";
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
  const dueIso = normalizeCalendarDateIso(payment.dueDate);
  if (isLateByDueDate(dueIso, now)) return "late";
  return "pending";
}
