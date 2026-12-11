import type { Id } from "../_generated/dataModel";
import type { MutationCtx, QueryCtx } from "../_generated/server";
import { computeStockFinancials } from "./vehicleFinance";
import { buildMonthlyProfitHistory } from "./vehicleMonthlyProfit";

export const monthlyProfitRowValidatorShape = {
  month: "",
  label: "",
  profit: 0,
  soldCount: 0,
  isCurrent: false,
};

export type DashboardStats = {
  total: number;
  emEstoque: number;
  vendidos: number;
  motos: {
    total: number;
    emEstoque: number;
    vendidos: number;
    investimento: number;
    lucro: number;
  };
  carros: {
    total: number;
    emEstoque: number;
    vendidos: number;
    investimento: number;
    lucro: number;
  };
  investimentoTotal: number;
  lucroTotal: number;
  estoque: {
    custos: number;
    fipe: number;
    comFipe: number;
    semFipe: number;
  };
  monthlyProfit: {
    history: Array<{
      month: string;
      label: string;
      profit: number;
      soldCount: number;
      isCurrent: boolean;
    }>;
    totalInPeriod: number;
  };
};

export async function computeAgencyDashboardStats(
  ctx: QueryCtx | MutationCtx,
  agencyId: Id<"cts">,
  nowMs: number,
): Promise<DashboardStats> {
  const vehicles = await ctx.db
    .query("vehicles")
    .withIndex("by_agency", (q) => q.eq("agencyId", agencyId))
    .collect();

  const allCosts = await ctx.db
    .query("vehicleCostItems")
    .withIndex("by_agency", (q) => q.eq("agencyId", agencyId))
    .collect();

  const costsByVehicle = new Map<Id<"vehicles">, number>();
  for (const cost of allCosts) {
    costsByVehicle.set(
      cost.vehicleId,
      (costsByVehicle.get(cost.vehicleId) ?? 0) + cost.amount,
    );
  }

  function statsForType(type: "moto" | "carro") {
    const subset = vehicles.filter((v) => v.vehicleType === type);
    let investimento = 0;
    let lucro = 0;
    for (const vehicle of subset) {
      const totalCost = costsByVehicle.get(vehicle._id) ?? 0;
      investimento += totalCost;
      if (vehicle.status === "vendido" && vehicle.salePrice !== undefined) {
        lucro += vehicle.salePrice - totalCost;
      }
    }
    return {
      total: subset.length,
      emEstoque: subset.filter((v) => v.status === "em_estoque").length,
      vendidos: subset.filter((v) => v.status === "vendido").length,
      investimento,
      lucro,
    };
  }

  const motos = statsForType("moto");
  const carros = statsForType("carro");
  const monthlyProfit = buildMonthlyProfitHistory(vehicles, costsByVehicle, 12, nowMs);
  const estoque = computeStockFinancials(vehicles, costsByVehicle);

  return {
    total: vehicles.length,
    emEstoque: vehicles.filter((v) => v.status === "em_estoque").length,
    vendidos: vehicles.filter((v) => v.status === "vendido").length,
    motos,
    carros,
    investimentoTotal: motos.investimento + carros.investimento,
    lucroTotal: motos.lucro + carros.lucro,
    estoque,
    monthlyProfit,
  };
}

export async function refreshAgencyDashboardSnapshot(
  ctx: MutationCtx,
  agencyId: Id<"cts">,
  nowMs: number,
): Promise<void> {
  const stats = await computeAgencyDashboardStats(ctx, agencyId, nowMs);
  const existing = await ctx.db
    .query("agencyDashboardSnapshots")
    .withIndex("by_agency", (q) => q.eq("agencyId", agencyId))
    .unique();

  if (existing) {
    await ctx.db.patch(existing._id, { stats, updatedAt: nowMs });
    return;
  }

  await ctx.db.insert("agencyDashboardSnapshots", {
    agencyId,
    stats,
    updatedAt: nowMs,
  });
}

const SNAPSHOT_MAX_AGE_MS = 5 * 60 * 1000;

export async function getAgencyDashboardStats(
  ctx: QueryCtx,
  agencyId: Id<"cts">,
  nowMs: number,
): Promise<DashboardStats> {
  const snapshot = await ctx.db
    .query("agencyDashboardSnapshots")
    .withIndex("by_agency", (q) => q.eq("agencyId", agencyId))
    .unique();

  if (snapshot && nowMs - snapshot.updatedAt <= SNAPSHOT_MAX_AGE_MS) {
    return snapshot.stats as DashboardStats;
  }

  return await computeAgencyDashboardStats(ctx, agencyId, nowMs);
}
