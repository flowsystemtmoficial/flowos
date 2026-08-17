import type { Doc, Id } from "../_generated/dataModel";
import type { MutationCtx, QueryCtx } from "../_generated/server";
import {
  buildBillableMemberMap,
  isEligibleForMonthlyBilling,
  listBillableMembersForCt,
} from "./billableMembers";
import {
  collectCurrentPendingMonthlyByStudent,
  collectOldestLateMonthlyByStudent,
  loadOpenPaymentsForCt,
} from "./lateMonthlyPayments";
import { paymentCountsTowardReceivables } from "./paymentReceivables";

const DEFAULT_BILLING_REMINDERS_ENABLED = true;

const MONTH_LABELS = [
  "janeiro",
  "fevereiro",
  "março",
  "abril",
  "maio",
  "junho",
  "julho",
  "agosto",
  "setembro",
  "outubro",
  "novembro",
  "dezembro",
] as const;

export type LateStudentEntry = {
  student: Doc<"members">;
  latePayment: Doc<"payments">;
};

export type PendingStudentEntry = {
  student: Doc<"members">;
  pendingPayment: Doc<"payments">;
};

export function getBillingRemindersEnabled(onboarding: Doc<"ctOnboarding"> | null): boolean {
  return onboarding?.notificationPrefs?.billingReminders ?? DEFAULT_BILLING_REMINDERS_ENABLED;
}

export function formatReferenceMonthLabel(referenceMonth: string): string {
  const [year, month] = referenceMonth.split("-").map(Number);
  if (!year || !month || month < 1 || month > 12) {
    return referenceMonth;
  }
  return `${MONTH_LABELS[month - 1]}/${year}`;
}

export async function getLateActiveStudentsForCt(
  ctx: QueryCtx | MutationCtx,
  ctId: Id<"cts">,
): Promise<LateStudentEntry[]> {
  const openPayments = await ctx.db
    .query("payments")
    .withIndex("by_ct", (q) => q.eq("ctId", ctId))
    .collect();

  const lateByStudent = collectOldestLateMonthlyByStudent(openPayments);

  const results: LateStudentEntry[] = [];
  for (const [studentId, latePayment] of lateByStudent.entries()) {
    const student = await ctx.db.get(studentId);
    if (student && isEligibleForMonthlyBilling(student)) {
      results.push({ student, latePayment });
    }
  }

  return results;
}

export async function userHasRegisteredPushToken(
  ctx: QueryCtx | MutationCtx,
  userId: Id<"users">,
): Promise<boolean> {
  const row = await ctx.db
    .query("pushDeviceTokens")
    .withIndex("by_user", (q) => q.eq("userId", userId))
    .first();
  return row !== null;
}

export async function getPendingActiveStudentsForCt(
  ctx: QueryCtx | MutationCtx,
  ctId: Id<"cts">,
  referenceMonth: string,
): Promise<PendingStudentEntry[]> {
  const openPayments = await loadOpenPaymentsForCt(ctx, ctId);
  const pendingByStudent = collectCurrentPendingMonthlyByStudent(
    openPayments,
    referenceMonth,
    undefined,
    { includeDueTodayAsPending: true },
  );

  const billableMembers = await listBillableMembersForCt(ctx, ctId);
  const activeStudentById = buildBillableMemberMap(billableMembers);

  const results: PendingStudentEntry[] = [];
  for (const [studentId, pendingPayment] of pendingByStudent.entries()) {
    if (!paymentCountsTowardReceivables(pendingPayment, activeStudentById)) {
      continue;
    }

    const student = await ctx.db.get(studentId);
    if (student && isEligibleForMonthlyBilling(student)) {
      results.push({ student, pendingPayment });
    }
  }

  return results;
}
