import type { Doc, Id } from "../_generated/dataModel";
import { computeVehicleFinance } from "./vehicleFinance";

function monthLabel(referenceMonth: string): string {
  const [year, month] = referenceMonth.split("-").map(Number);
  const d = new Date(Date.UTC(year, month - 1, 1));
  const label = d.toLocaleDateString("pt-BR", { month: "short", timeZone: "UTC" });
  return label.charAt(0).toUpperCase() + label.slice(1, 3);
}

export type MonthlyProfitRow = {
  month: string;
  label: string;
  profit: number;
  soldCount: number;
  isCurrent: boolean;
};

export function monthKeyFromTimestamp(ms: number): string {
  const d = new Date(ms);
  return `${d.getUTCFullYear()}-${String(d.getUTCMonth() + 1).padStart(2, "0")}`;
}

export function currentMonthKey(nowMs: number = Date.now()): string {
  return monthKeyFromTimestamp(nowMs);
}

function shiftMonthKey(monthKey: string, delta: number): string {
  const [year, month] = monthKey.split("-").map(Number);
  const d = new Date(Date.UTC(year, month - 1 + delta, 1));
  return `${d.getUTCFullYear()}-${String(d.getUTCMonth() + 1).padStart(2, "0")}`;
}

export function profitForVehicle(
  vehicle: Pick<Doc<"vehicles">, "salePrice" | "status">,
  totalCost: number,
): number | null {
  const finance = computeVehicleFinance(vehicle, [{ amount: totalCost }]);
  return finance.profit;
}

function saleMonthKey(vehicle: Pick<Doc<"vehicles">, "saleDate" | "updatedAt">): string {
  const ms = vehicle.saleDate ?? vehicle.updatedAt;
  return monthKeyFromTimestamp(ms);
}

export function buildMonthlyProfitHistory(
  vehicles: Doc<"vehicles">[],
  costsByVehicleId: Map<Id<"vehicles">, number>,
  months: number,
  nowMs: number = Date.now(),
): { history: MonthlyProfitRow[]; totalInPeriod: number } {
  const clampedMonths = Math.max(3, Math.min(12, months));
  const currentMonth = currentMonthKey(nowMs);

  const monthKeys: string[] = [];
  const startMonth = shiftMonthKey(currentMonth, -(clampedMonths - 1));
  let cursor = startMonth;
  while (true) {
    monthKeys.push(cursor);
    if (cursor === currentMonth) break;
    cursor = shiftMonthKey(cursor, 1);
  }

  const profitByMonth = new Map<string, number>();
  const countByMonth = new Map<string, number>();
  for (const key of monthKeys) {
    profitByMonth.set(key, 0);
    countByMonth.set(key, 0);
  }

  for (const vehicle of vehicles) {
    if (vehicle.status !== "vendido" || vehicle.salePrice === undefined) {
      continue;
    }
    const month = saleMonthKey(vehicle);
    if (!profitByMonth.has(month)) {
      continue;
    }
    const totalCost = costsByVehicleId.get(vehicle._id) ?? 0;
    const profit = profitForVehicle(vehicle, totalCost) ?? 0;
    profitByMonth.set(month, (profitByMonth.get(month) ?? 0) + profit);
    countByMonth.set(month, (countByMonth.get(month) ?? 0) + 1);
  }

  const history: MonthlyProfitRow[] = monthKeys.map((month) => ({
    month,
    label: monthLabel(month),
    profit: profitByMonth.get(month) ?? 0,
    soldCount: countByMonth.get(month) ?? 0,
    isCurrent: month === currentMonth,
  }));

  const totalInPeriod = history.reduce((sum, row) => sum + row.profit, 0);

  return { history, totalInPeriod };
}
