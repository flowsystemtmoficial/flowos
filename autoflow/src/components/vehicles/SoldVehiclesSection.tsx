import { useMemo, useState } from "react";
import { usePaginatedQuery } from "convex/react";
import { api } from "@convex/_generated/api";
import { useAuth } from "@/hooks/use-auth";
import { Search } from "lucide-react";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { VehicleCard, VehicleCardSkeleton } from "@/components/vehicles/VehicleCard";

export function SoldVehiclesSection() {
  const { token } = useAuth();
  const [search, setSearch] = useState("");

  const listArgs = useMemo(() => {
    if (!token) return "skip" as const;
    return {
      token,
      status: "vendido" as const,
      search: search || undefined,
    };
  }, [token, search]);

  const { results, status, loadMore } = usePaginatedQuery(
    api.vehicles.list,
    listArgs,
    { initialNumItems: 20 },
  );

  return (
    <div className="space-y-6">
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
          Nenhum veículo vendido.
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
    </div>
  );
}
