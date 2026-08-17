import { describe, expect, it } from "vitest";
import type { Doc } from "../_generated/dataModel";
import {
  resolveMonthlyPaymentCreationSkipReason,
  isPartnershipMonthlyMember,
} from "./ensureMonthlyPayments";
import { getNextReferenceMonth } from "./referenceMonth";

function makeStudent(overrides: Partial<Doc<"members">> = {}): Doc<"members"> {
  return {
    _id: "student1" as Doc<"members">["_id"],
    _creationTime: 0,
    ctId: "ct1" as Doc<"members">["ctId"],
    name: "Aluno Teste",
    roles: ["student"],
    studentStatus: "active",
    createdAt: Date.parse("2026-01-15T12:00:00.000Z"),
    updatedAt: Date.parse("2026-01-15T12:00:00.000Z"),
    dueDay: 1,
    finalAmount: 150,
    ...overrides,
  };
}

describe("getNextReferenceMonth", () => {
  it("returns July after June", () => {
    expect(getNextReferenceMonth("2026-06")).toBe("2026-07");
  });

  it("rolls year when December is paid", () => {
    expect(getNextReferenceMonth("2026-12")).toBe("2027-01");
  });
});

describe("resolveMonthlyPaymentCreationSkipReason", () => {
  const firstBillableMonth = "2026-01";

  it("allows creating July when June was paid", () => {
    expect(
      resolveMonthlyPaymentCreationSkipReason({
        student: makeStudent(),
        planType: "monthly",
        referenceMonth: "2026-07",
        firstBillableMonth,
        paymentExists: false,
      }),
    ).toBeNull();
  });

  it("skips when payment already exists (idempotent)", () => {
    expect(
      resolveMonthlyPaymentCreationSkipReason({
        student: makeStudent(),
        planType: "monthly",
        referenceMonth: "2026-07",
        firstBillableMonth,
        paymentExists: true,
      }),
    ).toBe("already_exists");
  });

  it("skips daily plans", () => {
    expect(
      resolveMonthlyPaymentCreationSkipReason({
        student: makeStudent(),
        planType: "daily",
        referenceMonth: "2026-07",
        firstBillableMonth,
        paymentExists: false,
      }),
    ).toBe("daily_plan");
  });

  it("skips partnership students", () => {
    expect(
      resolveMonthlyPaymentCreationSkipReason({
        student: makeStudent({ partnershipApprovalStatus: "approved" }),
        planType: "monthly",
        referenceMonth: "2026-07",
        firstBillableMonth,
        paymentExists: false,
      }),
    ).toBe("not_eligible");
  });

  it("skips admin-instructor exempt members", () => {
    expect(
      resolveMonthlyPaymentCreationSkipReason({
        student: makeStudent({ roles: ["admin", "instructor"] }),
        planType: "monthly",
        referenceMonth: "2026-07",
        firstBillableMonth,
        paymentExists: false,
      }),
    ).toBe("not_eligible");
  });
});

describe("isPartnershipMonthlyMember", () => {
  it("detects approved partnership students", () => {
    expect(isPartnershipMonthlyMember(makeStudent({ partnershipApprovalStatus: "approved" }))).toBe(
      true,
    );
  });

  it("ignores regular students", () => {
    expect(isPartnershipMonthlyMember(makeStudent())).toBe(false);
  });
});

describe("backfill next month reference", () => {
  it("maps June paid to July target month", () => {
    expect(getNextReferenceMonth("2026-06")).toBe("2026-07");
  });
});
