import { describe, expect, it } from "vitest";
import { buildMonthlyProfitHistory } from "./vehicleMonthlyProfit";
import type { Doc, Id } from "../_generated/dataModel";

const agencyId = "agency" as Id<"cts">;
const nowMs = Date.parse("2026-06-15T12:00:00.000Z");

function soldVehicle(
  id: string,
  saleDate: number,
  salePrice: number,
): Doc<"vehicles"> {
  return {
    _id: id as Id<"vehicles">,
    _creationTime: saleDate,
    agencyId,
    name: "Moto",
    vehicleType: "moto",
    plateOrChassis: "ABC1234",
    sourceType: "leilao",
    sourceName: "Leilão",
    saleDate,
    salePrice,
    status: "vendido",
    createdAt: saleDate,
    updatedAt: saleDate,
  };
}

describe("buildMonthlyProfitHistory", () => {
  it("agrupa lucro por mês com nowMs explícito", () => {
    const vehicles = [
      soldVehicle("v1", Date.parse("2026-05-10T00:00:00.000Z"), 10000),
      soldVehicle("v2", Date.parse("2026-06-05T00:00:00.000Z"), 8000),
    ];
    const costs = new Map<Id<"vehicles">, number>([
      ["v1" as Id<"vehicles">, 7000],
      ["v2" as Id<"vehicles">, 6000],
    ]);

    const { history, totalInPeriod } = buildMonthlyProfitHistory(
      vehicles,
      costs,
      6,
      nowMs,
    );

    expect(history).toHaveLength(6);
    expect(history.at(-1)?.isCurrent).toBe(true);
    expect(totalInPeriod).toBe(5000);
  });
});
