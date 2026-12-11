export const VEHICLE_SECTIONS = ["carros", "motos", "vendidos"] as const;

export type VehicleSection = (typeof VEHICLE_SECTIONS)[number];

export type StockVehicleSection = "carros" | "motos";

export const vehicleRoutes = {
  base: "/veiculos",
  carros: "/veiculos/carros",
  motos: "/veiculos/motos",
  vendidos: "/veiculos/vendidos",
} as const;

export function isVehicleSection(value: string): value is VehicleSection {
  return (VEHICLE_SECTIONS as readonly string[]).includes(value);
}

export function listHrefForVehicle(vehicle: {
  status: "em_estoque" | "vendido";
  vehicleType: "moto" | "carro";
}): string {
  if (vehicle.status === "vendido") {
    return vehicleRoutes.vendidos;
  }
  return vehicle.vehicleType === "moto" ? vehicleRoutes.motos : vehicleRoutes.carros;
}
