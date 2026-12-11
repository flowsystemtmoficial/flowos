import type { Doc } from "../_generated/dataModel";
import { deriveInstallmentStatus } from "./vehicleSaleLogic";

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

function dueMonthKey(dueDate: string): string {
  return dueDate.slice(0, 7);
}

export type ReceivablesProjectionRow = {
  month: string;
  label: string;
  amount: number;
  count: number;
  isCurrent: boolean;
};

export type ReceivablesProjection = {
  history: ReceivablesProjectionRow[];
  totalInPeriod: number;
  overdueRolledIntoCurrent: number;
};

type InstallmentInput = Pick<
  Doc<"vehicleInstallments">,
  "dueDate" | "expectedAmount" | "status"
>;

export function buildReceivablesProjection(
  installments: InstallmentInput[],
  today: string,
  months: number = 12,
): ReceivablesProjection {
  const clampedMonths = Math.max(3, Math.min(12, months));
  const currentMonth = today.slice(0, 7);

  const monthKeys: string[] = [];
  let cursor = currentMonth;
  for (let i = 0; i < clampedMonths; i++) {
    monthKeys.push(cursor);
    cursor = shiftMonthKey(cursor, 1);
  }

  const monthSet = new Set(monthKeys);
  const amountByMonth = new Map<string, number>();
  const countByMonth = new Map<string, number>();
  for (const key of monthKeys) {
    amountByMonth.set(key, 0);
    countByMonth.set(key, 0);
  }

  let overdueRolledIntoCurrent = 0;

  for (const installment of installments) {
    if (installment.status === "cancelled") {
      continue;
    }

    const status = deriveInstallmentStatus(installment, today);
    if (status === "paid" || status === "cancelled") {
      continue;
    }

    const dueMonth = dueMonthKey(installment.dueDate);
    let targetMonth: string;

    if (status === "late" && dueMonth < currentMonth) {
      targetMonth = currentMonth;
      overdueRolledIntoCurrent += installment.expectedAmount;
    } else if (monthSet.has(dueMonth)) {
      targetMonth = dueMonth;
    } else {
      continue;
    }

    amountByMonth.set(
      targetMonth,
      (amountByMonth.get(targetMonth) ?? 0) + installment.expectedAmount,
    );
    countByMonth.set(targetMonth, (countByMonth.get(targetMonth) ?? 0) + 1);
  }

  const history: ReceivablesProjectionRow[] = monthKeys.map((month) => ({
    month,
    label: monthLabel(month),
    amount: amountByMonth.get(month) ?? 0,
    count: countByMonth.get(month) ?? 0,
    isCurrent: month === currentMonth,
  }));

  const totalInPeriod = history.reduce((sum, row) => sum + row.amount, 0);

  return { history, totalInPeriod, overdueRolledIntoCurrent };
}
