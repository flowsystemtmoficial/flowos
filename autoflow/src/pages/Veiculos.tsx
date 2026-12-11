import { Redirect, useRoute } from "wouter";
import { VehiclesLayout } from "@/components/vehicles/VehiclesLayout";
import { StockVehiclesSection } from "@/components/vehicles/StockVehiclesSection";
import { SoldVehiclesSection } from "@/components/vehicles/SoldVehiclesSection";
import {
  isVehicleSection,
  vehicleRoutes,
} from "@/lib/vehicleRoutes";

export default function Veiculos() {
  const [, params] = useRoute("/veiculos/:section");
  const sectionParam = params?.section ?? "";

  if (!sectionParam || !isVehicleSection(sectionParam)) {
    return <Redirect to={vehicleRoutes.carros} />;
  }

  return (
    <VehiclesLayout activeSection={sectionParam}>
      {sectionParam === "vendidos" ? (
        <SoldVehiclesSection />
      ) : (
        <StockVehiclesSection section={sectionParam} />
      )}
    </VehiclesLayout>
  );
}
