import { describe, expect, it } from "vitest";
import { computeStockFinancials, computeVehicleFinance } from "./vehicleFinance";
import type { Id } from "../_generated/dataModel";

const agencyId = "agency" as Id<"cts">;

describe("computeStockFinancials", () => {
  it("agrega custos e FIPE apenas para veículos em estoque", () => {
    const v1 = {
      _id: "v1" as Id<"vehicles">,
      agencyId,
      status: "em_estoque" as const,
      fipeValue: 10000,
    };
    const v2 = {
      _id: "v2" as Id<"vehicles">,
      agencyId,
      status: "vendido" as const,
      fipeValue: 20000,
    };
    const v3 = {
      _id: "v3" as Id<"vehicles">,
      agencyId,
      status: "em_estoque" as const,
      fipeValue: undefined,
    };

    const costs = new Map<Id<"vehicles">, number>([
      ["v1" as Id<"vehicles">, 1500],
      ["v2" as Id<"vehicles">, 500],
      ["v3" as Id<"vehicles">, 800],
    ]);

    const result = computeStockFinancials([v1, v2, v3], costs);
    expect(result).toEqual({
      custos: 2300,
      fipe: 10000,
      comFipe: 1,
      semFipe: 1,
    });
  });
});

describe("computeVehicleFinance", () => {
  it("calcula lucro e margem para veículo vendido", () => {
    const result = computeVehicleFinance(
      { salePrice: 12000, status: "vendido" },
      [{ amount: 9000 }],
    );
    expect(result.totalCost).toBe(9000);
    expect(result.profit).toBe(3000);
    expect(result.marginPercent).toBe(25);
  });

  it("retorna lucro nulo para veículo em estoque", () => {
    const result = computeVehicleFinance(
      { salePrice: 12000, status: "em_estoque" },
      [{ amount: 9000 }],
    );
    expect(result.profit).toBeNull();
    expect(result.marginPercent).toBeNull();
  });
});
