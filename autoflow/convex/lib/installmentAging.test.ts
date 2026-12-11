import { describe, expect, it } from "vitest";
import { buildAgingReport } from "./installmentAging";
import type { Id } from "../_generated/dataModel";

const clientId = "client1" as Id<"clients">;
const vehicleId = "vehicle1" as Id<"vehicles">;

function installment(
  id: string,
  dueDate: string,
  status: "pending" | "late" | "paid" | "cancelled" = "pending",
) {
  return {
    _id: id as Id<"vehicleInstallments">,
    clientId,
    vehicleId,
    installmentNumber: 1,
    dueDate,
    expectedAmount: 1000,
    status,
  };
}

describe("buildAgingReport", () => {
  it("classifica parcelas atrasadas nos buckets corretos", () => {
    const today = "2026-06-22";
    const report = buildAgingReport(
      [
        installment("i1", "2026-06-01"),
        installment("i2", "2026-05-01"),
        installment("i3", "2026-04-01"),
        installment("i4", "2026-01-01"),
        installment("i5", "2026-06-22", "paid"),
        installment("i6", "2026-01-01", "cancelled"),
      ],
      today,
    );

    expect(report.totalCount).toBe(4);
    expect(report.totalOverdue).toBe(4000);

    const bucket1 = report.buckets.find((b) => b.id === "1-30");
    const bucket2 = report.buckets.find((b) => b.id === "31-60");
    const bucket3 = report.buckets.find((b) => b.id === "61-90");
    const bucket4 = report.buckets.find((b) => b.id === "90+");

    expect(bucket1?.count).toBe(1);
    expect(bucket2?.count).toBe(1);
    expect(bucket3?.count).toBe(1);
    expect(bucket4?.count).toBe(1);

    expect(report.installments[0]?.daysOverdue).toBeGreaterThanOrEqual(
      report.installments[1]?.daysOverdue ?? 0,
    );
  });

  it("ignora parcelas pagas e canceladas", () => {
    const report = buildAgingReport(
      [
        installment("i1", "2026-01-01", "paid"),
        installment("i2", "2026-01-01", "cancelled"),
      ],
      "2026-06-22",
    );

    expect(report.totalCount).toBe(0);
    expect(report.installments).toHaveLength(0);
  });
});
