import type { Doc, Id } from "../_generated/dataModel";

export type VehicleFinance = {
  totalCost: number;
  profit: number | null;
  marginPercent: number | null;
};

export type StockFinancials = {
  custos: number;
  fipe: number;
  comFipe: number;
  semFipe: number;
};

export function computeStockFinancials(
  stockVehicles: Array<
    Pick<Doc<"vehicles">, "_id" | "status" | "fipeValue">
  >,
  costsByVehicle: Map<Id<"vehicles">, number>,
): StockFinancials {
  let custos = 0;
  let fipe = 0;
  let comFipe = 0;
  let semFipe = 0;

  for (const vehicle of stockVehicles) {
    if (vehicle.status !== "em_estoque") continue;

    custos += costsByVehicle.get(vehicle._id) ?? 0;

    if (
      vehicle.fipeValue !== undefined &&
      vehicle.fipeValue > 0
    ) {
      fipe += vehicle.fipeValue;
      comFipe += 1;
    } else {
      semFipe += 1;
    }
  }

  return { custos, fipe, comFipe, semFipe };
}

export function computeVehicleFinance(
  vehicle: Pick<Doc<"vehicles">, "salePrice" | "status">,
  costs: Array<Pick<Doc<"vehicleCostItems">, "amount">>,
): VehicleFinance {
  const totalCost = costs.reduce((sum, item) => sum + item.amount, 0);
  const salePrice = vehicle.salePrice;

  if (salePrice === undefined || vehicle.status !== "vendido") {
    return { totalCost, profit: null, marginPercent: null };
  }

  const profit = salePrice - totalCost;
  const marginPercent =
    salePrice > 0 ? Math.round((profit / salePrice) * 10000) / 100 : null;

  return { totalCost, profit, marginPercent };
}
