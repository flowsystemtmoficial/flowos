import { describe, expect, it } from "vitest";
import { paymentNeedsAdminConfirmation } from "./paymentInbox";

describe("paymentNeedsAdminConfirmation", () => {
  it("returns true for cash pending approval", () => {
    expect(
      paymentNeedsAdminConfirmation(
        {
          type: "monthly",
          status: "pending",
          paymentMethod: "cash",
          cashApprovalStatus: "pending",
        },
        [{ type: "monthly", status: "paid" }],
      ),
    ).toBe(true);
  });

  it("returns true for first monthly payment without prior paid records", () => {
    expect(
      paymentNeedsAdminConfirmation(
        {
          type: "monthly",
          status: "pending",
          paymentMethod: "pix",
          cashApprovalStatus: undefined,
        },
        [{ type: "monthly", status: "pending" }],
      ),
    ).toBe(true);
  });

  it("returns false for recurring monthly payment with paid history", () => {
    expect(
      paymentNeedsAdminConfirmation(
        {
          type: "monthly",
          status: "pending",
          paymentMethod: "pix",
          cashApprovalStatus: undefined,
        },
        [
          { type: "monthly", status: "paid" },
          { type: "monthly", status: "pending" },
        ],
      ),
    ).toBe(false);
  });

  it("returns false for non-monthly payments", () => {
    expect(
      paymentNeedsAdminConfirmation(
        {
          type: "daily",
          status: "pending",
          paymentMethod: "pix",
          cashApprovalStatus: undefined,
        },
        [],
      ),
    ).toBe(false);
  });
});
