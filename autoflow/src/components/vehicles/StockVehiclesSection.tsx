import { useMemo, useState } from "react";
import { usePaginatedQuery } from "convex/react";
import { api } from "@convex/_generated/api";
import { useAuth } from "@/hooks/use-auth";
import { Plus, Search } from "lucide-react";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { VehicleFormDialog } from "@/components/vehicles/VehicleFormDialog";
import { VehicleCard, VehicleCardSkeleton } from "@/components/vehicles/VehicleCard";
import type { StockVehicleSection } from "@/lib/vehicleRoutes";

const SECTION_CONFIG: Record<
  StockVehicleSection,
  {
    emptyMessage: string;
    vehicleType: "moto" | "carro";
  }
> = {
  motos: {
    emptyMessage: "Nenhuma moto cadastrada.",
    vehicleType: "moto",
  },
  carros: {
    emptyMessage: "Nenhum carro cadastrado.",
    vehicleType: "carro",
  },
};

interface StockVehiclesSectionProps {
  section: StockVehicleSection;
}

export function StockVehiclesSection({ section }: StockVehiclesSectionProps) {
  const { token } = useAuth();
  const [search, setSearch] = useState("");
  const [modalOpen, setModalOpen] = useState(false);

  const config = SECTION_CONFIG[section];

  const listArgs = useMemo(() => {
    if (!token) return "skip" as const;
    return {
      token,
      status: "em_estoque" as const,
      search: search || undefined,
      vehicleType: config.vehicleType,
    };
  }, [token, search, config.vehicleType]);

  const { results, status, loadMore } = usePaginatedQuery(
    api.vehicles.list,
    listArgs,
    { initialNumItems: 20 },
  );

  return (
    <div className="space-y-6">
      <div className="flex justify-end">
        <Button onClick={() => setModalOpen(true)}>
          <Plus className="w-4 h-4 mr-2" />
          Novo veículo
        </Button>
      </div>

      <div className="relative max-w-md">
        <Search className="absolute left-3 top-1/2 -translate-y-1/2 w-4 h-4 text-muted-foreground" />
        <Input
          className="pl-9"
          placeholder="Buscar por nome, placa ou origem..."
          value={search}
          onChange={(e) => setSearch(e.target.value)}
        />
      </div>

      {status === "LoadingFirstPage" ? (
        <div className="grid min-w-0 gap-4 sm:grid-cols-2">
          {Array.from({ length: 4 }).map((_, i) => (
            <VehicleCardSkeleton key={i} />
          ))}
        </div>
      ) : results.length === 0 ? (
        <div className="text-center py-16 text-muted-foreground border border-dashed border-white/10 rounded-xl">
          {config.emptyMessage}
        </div>
      ) : (
        <>
          <div className="grid min-w-0 gap-4 sm:grid-cols-2">
            {results.map((vehicle) => (
              <VehicleCard key={vehicle._id} vehicle={vehicle} />
            ))}
          </div>
          {status === "CanLoadMore" && (
            <div className="flex justify-center pt-4 pb-2">
              <Button variant="outline" onClick={() => loadMore(20)}>
                Carregar mais
              </Button>
            </div>
          )}
        </>
      )}

      <VehicleFormDialog
        open={modalOpen}
        onOpenChange={setModalOpen}
        defaultVehicleType={config.vehicleType}
      />
    </div>
  );
}
