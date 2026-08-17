import type { Doc, Id } from "../_generated/dataModel";
import type { MutationCtx, QueryCtx } from "../_generated/server";
import {
  buildBillableMemberMap,
  hasStudentBilling,
  isPureInstructorBillable,
  listBillableMembersForCt,
} from "./billableMembers";
import { resolveMemberFk } from "./memberHelpers";
import { paymentCountsTowardReceivables } from "./paymentReceivables";

type BillableFinanceCtx = QueryCtx | MutationCtx;

export type BillableFinanceContext = {
  billableMembers: Doc<"members">[];
  billableMemberIds: Set<Id<"members">>;
  billableMemberById: Map<Id<"members">, Doc<"members">>;
  expectedRevenue: number;
};

export async function loadBillableFinanceContext(
  ctx: BillableFinanceCtx,
  ctId: Id<"cts">,
): Promise<BillableFinanceContext> {
  const billableMembers = await listBillableMembersForCt(ctx, ctId);
  const billableMemberIds = new Set(billableMembers.map((m) => m._id));
  const billableMemberById = buildBillableMemberMap(billableMembers);
  const expectedRevenue = billableMembers.reduce((acc, m) => acc + (m.finalAmount ?? 0), 0);

  return {
    billableMembers,
    billableMemberIds,
    billableMemberById,
    expectedRevenue,
  };
}

export function sumBillableReceivedRevenue(
  payments: Doc<"payments">[],
  billableMemberById: Map<Id<"members">, Doc<"members">>,
): number {
  return payments
    .filter((p) => p.status === "paid" && paymentCountsTowardReceivables(p, billableMemberById))
    .reduce((acc, p) => acc + p.paidAmount, 0);
}

function sumExpectedForMembers(members: Doc<"members">[]): number {
  return members.reduce((acc, m) => acc + (m.finalAmount ?? 0), 0);
}

function memberReceivableBucket(member: Doc<"members">): "student" | "instructor" | null {
  if (hasStudentBilling(member)) return "student";
  if (isPureInstructorBillable(member)) return "instructor";
  return null;
}

export type BillableFinanceBreakdown = {
  studentsExpected: number;
  instructorsExpected: number;
  combinedExpected: number;
  studentsReceived: number;
  instructorsReceived: number;
  combinedReceived: number;
  studentsPending: number;
  instructorsPending: number;
  studentsLate: number;
  instructorsLate: number;
};

export function computeBillableFinanceBreakdown(
  billableMembers: Doc<"members">[],
  payments: Doc<"payments">[],
): BillableFinanceBreakdown {
  const billableMemberById = buildBillableMemberMap(billableMembers);
  const studentMembers = billableMembers.filter((m) => memberReceivableBucket(m) === "student");
  const instructorMembers = billableMembers.filter(
    (m) => memberReceivableBucket(m) === "instructor",
  );

  const studentsExpected = sumExpectedForMembers(studentMembers);
  const instructorsExpected = sumExpectedForMembers(instructorMembers);
  const combinedExpected = studentsExpected + instructorsExpected;

  let studentsReceived = 0;
  let instructorsReceived = 0;
  let studentsPending = 0;
  let instructorsPending = 0;
  let studentsLate = 0;
  let instructorsLate = 0;

  for (const payment of payments) {
    if (!paymentCountsTowardReceivables(payment, billableMemberById)) continue;

    const memberId = resolveMemberFk(payment);
    if (!memberId) continue;

    const member = billableMemberById.get(memberId);
    if (!member) continue;

    const bucket = memberReceivableBucket(member);
    if (!bucket) continue;

    if (payment.status === "paid") {
      if (bucket === "student") studentsReceived += payment.paidAmount;
      else instructorsReceived += payment.paidAmount;
    } else if (payment.status === "pending") {
      if (bucket === "student") studentsPending += payment.expectedAmount;
      else instructorsPending += payment.expectedAmount;
    } else if (payment.status === "late") {
      if (bucket === "student") studentsLate += payment.expectedAmount;
      else instructorsLate += payment.expectedAmount;
    }
  }

  return {
    studentsExpected,
    instructorsExpected,
    combinedExpected,
    studentsReceived,
    instructorsReceived,
    combinedReceived: studentsReceived + instructorsReceived,
    studentsPending,
    instructorsPending,
    studentsLate,
    instructorsLate,
  };
}
