export const VEHICLE_TYPE_LABELS = {
  moto: "Moto",
  carro: "Carro",
} as const;

export const VEHICLE_STATUS_LABELS = {
  em_estoque: "Em estoque",
  vendido: "Vendido",
} as const;

export const VEHICLE_SOURCE_TYPE_LABELS = {
  fornecedor: "Fornecedor",
  leilao: "Leilão",
} as const;

export const VEHICLE_COST_CATEGORY_LABELS = {
  custos: "Custos",
  pecas: "Peças",
  outros: "Outros custos",
} as const;

export type VehicleType = keyof typeof VEHICLE_TYPE_LABELS;
export type VehicleStatus = keyof typeof VEHICLE_STATUS_LABELS;
export type VehicleCostCategory = keyof typeof VEHICLE_COST_CATEGORY_LABELS;
