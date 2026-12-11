import { v } from "convex/values";

export const vehicleTypeValidator = v.union(
  v.literal("moto"),
  v.literal("carro"),
);

export const vehicleSourceTypeValidator = v.union(
  v.literal("fornecedor"),
  v.literal("leilao"),
);

export const vehicleStatusValidator = v.union(
  v.literal("em_estoque"),
  v.literal("vendido"),
);

export const vehicleCostCategoryValidator = v.union(
  v.literal("custos"),
  v.literal("pecas"),
  v.literal("outros"),
);
