import type { Doc } from "../_generated/dataModel";

type InstallmentInput = Pick<
  Doc<"vehicleInstallments">,
  "paidAmount" | "paidAt" | "status"
>;

type CostInput = Pick<Doc<"vehicleCostItems">, "amount" | "createdAt">;

export type CashFlowRow = {
  month: string;
  label: string;
  inflows: number;
  outflows: number;
  net: number;
  isCurrent: boolean;
};

export type CashFlowReport = {
  history: CashFlowRow[];
  totalInflows: number;
  totalOutflows: number;
  totalNet: number;
};

function monthLabel(referenceMonth: string): string {
  const [year, month] = referenceMonth.split("-").map(Number);
  const d = new Date(Date.UTC(year, month - 1, 1));
  const label = d.toLocaleDateString("pt-BR", { month: "short", timeZone: "UTC" });
  return label.charAt(0).toUpperCase() + label.slice(1, 3);
}

function shiftMonthKey(monthKey: string, delta: number): string {
  const [year, month] = monthKey.split("-").map(Number);
  const d = new Date(Date.UTC(year, month - 1 + delta, 1));
  return `${d.getUTCFullYear()}-${String(d.getUTCMonth() + 1).padStart(2, "0")}`;
}

function paidMonthKey(paidAt: string): string {
  return paidAt.slice(0, 7);
}

function costMonthKey(createdAt: number): string {
  const d = new Date(createdAt);
  return `${d.getUTCFullYear()}-${String(d.getUTCMonth() + 1).padStart(2, "0")}`;
}

export function buildCashFlowReport(
  installments: InstallmentInput[],
  costs: CostInput[],
  today: string,
  months: number = 12,
): CashFlowReport {
  const clampedMonths = Math.max(3, Math.min(12, months));
  const currentMonth = today.slice(0, 7);

  const monthKeys: string[] = [];
  let cursor = shiftMonthKey(currentMonth, -(clampedMonths - 1));
  for (let i = 0; i < clampedMonths; i++) {
    monthKeys.push(cursor);
    cursor = shiftMonthKey(cursor, 1);
  }

  const inflowsByMonth = new Map<string, number>();
  const outflowsByMonth = new Map<string, number>();

  for (const key of monthKeys) {
    inflowsByMonth.set(key, 0);
    outflowsByMonth.set(key, 0);
  }

  for (const installment of installments) {
    if (installment.status !== "paid" || !installment.paidAt) continue;
    const month = paidMonthKey(installment.paidAt);
    if (!inflowsByMonth.has(month)) continue;
    inflowsByMonth.set(
      month,
      (inflowsByMonth.get(month) ?? 0) + installment.paidAmount,
    );
  }

  for (const cost of costs) {
    const month = costMonthKey(cost.createdAt);
    if (!outflowsByMonth.has(month)) continue;
    outflowsByMonth.set(month, (outflowsByMonth.get(month) ?? 0) + cost.amount);
  }

  const history: CashFlowRow[] = monthKeys.map((month) => {
    const inflows = inflowsByMonth.get(month) ?? 0;
    const outflows = outflowsByMonth.get(month) ?? 0;
    return {
      month,
      label: monthLabel(month),
      inflows,
      outflows,
      net: Math.round((inflows - outflows) * 100) / 100,
      isCurrent: month === currentMonth,
    };
  });

  const totalInflows = history.reduce((sum, row) => sum + row.inflows, 0);
  const totalOutflows = history.reduce((sum, row) => sum + row.outflows, 0);

  return {
    history,
    totalInflows: Math.round(totalInflows * 100) / 100,
    totalOutflows: Math.round(totalOutflows * 100) / 100,
    totalNet: Math.round((totalInflows - totalOutflows) * 100) / 100,
  };
}
