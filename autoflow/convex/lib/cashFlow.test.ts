import { describe, expect, it } from "vitest";
import { buildCashFlowReport } from "./cashFlow";

describe("buildCashFlowReport", () => {
  it("agrupa entradas e saídas por mês", () => {
    const report = buildCashFlowReport(
      [
        { paidAmount: 1000, paidAt: "2026-05-15", status: "paid" },
        { paidAmount: 500, paidAt: "2026-06-10", status: "paid" },
        { paidAmount: 200, paidAt: "2026-06-20", status: "paid" },
        { paidAmount: 999, paidAt: "2026-06-20", status: "pending" },
      ],
      [
        { amount: 300, createdAt: Date.parse("2026-05-01T00:00:00.000Z") },
        { amount: 150, createdAt: Date.parse("2026-06-15T00:00:00.000Z") },
      ],
      "2026-06-22",
      3,
    );

    expect(report.history).toHaveLength(3);
    expect(report.history.at(-1)?.isCurrent).toBe(true);

    const may = report.history.find((row) => row.month === "2026-05");
    const jun = report.history.find((row) => row.month === "2026-06");

    expect(may?.inflows).toBe(1000);
    expect(may?.outflows).toBe(300);
    expect(may?.net).toBe(700);

    expect(jun?.inflows).toBe(700);
    expect(jun?.outflows).toBe(150);
    expect(jun?.net).toBe(550);

    expect(report.totalInflows).toBe(1700);
    expect(report.totalOutflows).toBe(450);
    expect(report.totalNet).toBe(1250);
  });

  it("retorna zeros quando não há movimentação", () => {
    const report = buildCashFlowReport([], [], "2026-06-22", 3);

    expect(report.totalInflows).toBe(0);
    expect(report.totalOutflows).toBe(0);
    expect(report.totalNet).toBe(0);
    expect(report.history.every((row) => row.inflows === 0 && row.outflows === 0)).toBe(true);
  });
});
