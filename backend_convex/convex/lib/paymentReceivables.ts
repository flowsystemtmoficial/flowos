import type { Doc, Id } from "../_generated/dataModel";
import { buildBillableMemberMap } from "./billableMembers";
import { resolveMemberFk, type LegacyMemberId } from "./memberHelpers";

/** @deprecated Use buildBillableMemberMap */
export function buildActiveStudentMap(students: Doc<"members">[]) {
  return buildBillableMemberMap(students);
}

export { buildBillableMemberMap };

/** Pagamentos que entram em A Vencer / Inadimplência na dashboard. */
export function paymentCountsTowardReceivables(
  payment: {
    studentId?: LegacyMemberId;
    memberId?: Id<"members">;
    expectedAmount: number;
  },
  activeStudentById: Map<Id<"members">, Doc<"members">>,
): boolean {
  if (payment.expectedAmount <= 0) return false;
  const memberId = resolveMemberFk(payment);
  if (!memberId) return false;

  const student = activeStudentById.get(memberId);
  if (!student) return false;

  if (
    student.partnershipApprovalStatus === "pending" ||
    student.partnershipApprovalStatus === "approved"
  ) {
    return false;
  }

  if ((student.finalAmount ?? 0) <= 0) return false;

  return true;
}
