import { describe, expect, it } from "vitest";
import { getPaymentDisplayStatus } from "./paymentDisplayStatus";

describe("getPaymentDisplayStatus", () => {
  it("returns paid if payment status is paid", () => {
    expect(
      getPaymentDisplayStatus({
        status: "paid",
        dueDate: "2026-07-30",
      }),
    ).toBe("paid");
  });

  it("returns paid if due date is in the future", () => {
    // Current date: July 14, 2026
    const now = new Date("2026-07-14T12:00:00Z");
    expect(
      getPaymentDisplayStatus(
        {
          status: "pending",
          dueDate: "2026-07-30",
        },
        now,
      ),
    ).toBe("paid");
  });

  it("returns paid if due date is today", () => {
    // Current date: July 30, 2026
    const now = new Date("2026-07-30T12:00:00.000-03:00");
    expect(
      getPaymentDisplayStatus(
        {
          status: "pending",
          dueDate: "2026-07-30",
        },
        now,
      ),
    ).toBe("paid");
  });

  it("returns pending if due date has passed but is within grace days", () => {
    // Current date: July 31, 2026 (1 day past due)
    const now = new Date("2026-07-31T12:00:00.000-03:00");
    expect(
      getPaymentDisplayStatus(
        {
          status: "pending",
          dueDate: "2026-07-30",
        },
        now,
      ),
    ).toBe("pending");
  });

  it("returns late if due date has passed and exceeds grace days (3 days default)", () => {
    // Current date: August 2, 2026 (3 days past due)
    const now = new Date("2026-08-02T12:00:00.000-03:00");
    expect(
      getPaymentDisplayStatus(
        {
          status: "pending",
          dueDate: "2026-07-30",
        },
        now,
      ),
    ).toBe("late");
  });

  it("returns pending if due date is today and includeDueTodayAsPending is true", () => {
    // Current date: July 30, 2026
    const now = new Date("2026-07-30T12:00:00.000-03:00");
    expect(
      getPaymentDisplayStatus(
        {
          status: "pending",
          dueDate: "2026-07-30",
        },
        now,
        { includeDueTodayAsPending: true },
      ),
    ).toBe("pending");
  });
});
