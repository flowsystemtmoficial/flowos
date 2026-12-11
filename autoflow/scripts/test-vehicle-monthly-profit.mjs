#!/usr/bin/env node
/**
 * Testes leves para buildMonthlyProfitHistory (lógica espelhada para execução em Node).
 * Uso: node scripts/test-vehicle-monthly-profit.mjs
 */

function monthKeyFromTimestamp(ms) {
  const d = new Date(ms);
  return `${d.getUTCFullYear()}-${String(d.getUTCMonth() + 1).padStart(2, "0")}`;
}

function shiftMonthKey(monthKey, delta) {
  const [year, month] = monthKey.split("-").map(Number);
  const d = new Date(Date.UTC(year, month - 1 + delta, 1));
  return `${d.getUTCFullYear()}-${String(d.getUTCMonth() + 1).padStart(2, "0")}`;
}

function profitForVehicle(vehicle, totalCost) {
  if (vehicle.salePrice === undefined || vehicle.status !== "vendido") return null;
  return vehicle.salePrice - totalCost;
}

function buildMonthlyProfitHistory(vehicles, costsByVehicleId, months, nowMs = Date.now()) {
  const clampedMonths = Math.max(3, Math.min(12, months));
  const currentMonth = monthKeyFromTimestamp(nowMs);
  const monthKeys = [];
  const startMonth = shiftMonthKey(currentMonth, -(clampedMonths - 1));
  let cursor = startMonth;
  while (true) {
    monthKeys.push(cursor);
    if (cursor === currentMonth) break;
    cursor = shiftMonthKey(cursor, 1);
  }

  const profitByMonth = new Map(monthKeys.map((k) => [k, 0]));
  const countByMonth = new Map(monthKeys.map((k) => [k, 0]));

  for (const vehicle of vehicles) {
    if (vehicle.status !== "vendido" || vehicle.salePrice === undefined) continue;
    const month = monthKeyFromTimestamp(vehicle.saleDate ?? vehicle.updatedAt);
    if (!profitByMonth.has(month)) continue;
    const totalCost = costsByVehicleId.get(vehicle._id) ?? 0;
    const profit = profitForVehicle(vehicle, totalCost) ?? 0;
    profitByMonth.set(month, profitByMonth.get(month) + profit);
    countByMonth.set(month, countByMonth.get(month) + 1);
  }

  const history = monthKeys.map((month) => ({
    month,
    profit: profitByMonth.get(month),
    soldCount: countByMonth.get(month),
    isCurrent: month === currentMonth,
  }));

  return { history, totalInPeriod: history.reduce((s, r) => s + r.profit, 0) };
}

function assert(condition, message) {
  if (!condition) {
    console.error(`FAIL: ${message}`);
    process.exit(1);
  }
}

const now = new Date("2026-06-15T12:00:00Z").getTime();
const vehicles = [
  {
    _id: "a",
    status: "vendido",
    salePrice: 15000,
    saleDate: new Date("2026-05-10T12:00:00Z").getTime(),
    updatedAt: now,
  },
  {
    _id: "b",
    status: "vendido",
    salePrice: 8000,
    updatedAt: new Date("2026-06-01T12:00:00Z").getTime(),
  },
  {
    _id: "c",
    status: "em_estoque",
    salePrice: 5000,
    updatedAt: now,
  },
];

const costs = new Map([
  ["a", 10000],
  ["b", 9000],
]);

const { history, totalInPeriod } = buildMonthlyProfitHistory(vehicles, costs, 12, now);

const may = history.find((r) => r.month === "2026-05");
assert(may?.profit === 5000, `Maio lucro 5000, got ${may?.profit}`);
assert(may?.soldCount === 1, `Maio vendas 1, got ${may?.soldCount}`);

const jun = history.find((r) => r.month === "2026-06");
assert(jun?.profit === -1000, `Junho lucro -1000, got ${jun?.profit}`);

assert(totalInPeriod === 4000, `Total 4000, got ${totalInPeriod}`);
assert(history.length === 12, `12 meses, got ${history.length}`);

console.log("OK: vehicleMonthlyProfit tests passed");
