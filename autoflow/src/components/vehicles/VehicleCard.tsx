import { Link } from "wouter";
import type { Id } from "@convex/_generated/dataModel";
import { Badge } from "@/components/ui/badge";
import { displayCurrency } from "@/lib/hideValues";
import { useHideValues } from "@/hooks/use-hide-values";
import {
  VEHICLE_STATUS_LABELS,
  VEHICLE_TYPE_LABELS,
} from "@/lib/vehicles";
import { Bike, Car } from "lucide-react";
import { useQuery } from "convex/react";
import { api } from "@convex/_generated/api";
import { useAuth } from "@/hooks/use-auth";
import { isBundledOrPublicImageSrc } from "@/lib/imageSrc";
import { Skeleton } from "@/components/ui/skeleton";

type VehicleCardProps = {
  vehicle: {
    _id: Id<"vehicles">;
    name: string;
    vehicleType: "moto" | "carro";
    plateOrChassis: string;
    sourceName: string;
    status: "em_estoque" | "vendido";
    salePrice?: number;
    photoStorageId?: Id<"_storage">;
    finance: {
      totalCost: number;
      profit: number | null;
    };
  };
};

export function VehicleCard({ vehicle }: VehicleCardProps) {
  const Icon = vehicle.vehicleType === "moto" ? Bike : Car;
  const profit = vehicle.finance.profit;
  const { token } = useAuth();
  const { hideValues } = useHideValues();
  const isStorageId =
    vehicle.photoStorageId &&
    !isBundledOrPublicImageSrc(vehicle.photoStorageId as string);
  const signedUrl = useQuery(
    api.auth.getFileUrl,
    isStorageId && token ? { token, storageId: vehicle.photoStorageId as string } : "skip"
  );

  return (
    <Link href={`/veiculo/${vehicle._id}`} className="block w-full min-w-0">
      <article className="w-full min-w-0 rounded-xl border border-white/5 bg-card shadow-[var(--shadow-card)] hover:border-primary/40 transition-colors cursor-pointer overflow-hidden">
        {isStorageId && (
        <div className="aspect-video w-full bg-white/5 border-b border-white/5">
          {signedUrl ? (
            <img
              src={signedUrl}
              alt={vehicle.name}
              className="h-full w-full object-cover"
            />
          ) : (
            <Skeleton className="h-full w-full" />
          )}
        </div>
      )}
        <div className="p-4">
        <div className="flex items-start justify-between gap-3">
          <div className="flex items-center gap-3 min-w-0">
            <div className="flex h-10 w-10 shrink-0 items-center justify-center rounded-lg bg-primary/10 text-primary">
              <Icon className="h-5 w-5" />
            </div>
            <div className="min-w-0">
              <h3 className="font-medium truncate">{vehicle.name}</h3>
              <p className="text-sm text-muted-foreground truncate">
                {vehicle.plateOrChassis} · {vehicle.sourceName}
              </p>
            </div>
          </div>
          <Badge
            variant="secondary"
            className={
              vehicle.status === "vendido"
                ? "shrink-0 bg-success/15 text-success border-success/30"
                : "shrink-0 bg-white/5 text-foreground border-white/5"
            }
          >
            {VEHICLE_STATUS_LABELS[vehicle.status]}
          </Badge>
        </div>
        <div className="mt-4 grid grid-cols-3 gap-2 text-sm">
          <div className="min-w-0">
            <p className="text-muted-foreground text-xs">Tipo</p>
            <p className="truncate">{VEHICLE_TYPE_LABELS[vehicle.vehicleType]}</p>
          </div>
          <div className="min-w-0">
            <p className="text-muted-foreground text-xs">Custo total</p>
            <p className="truncate text-xs">
              {displayCurrency(vehicle.finance.totalCost, hideValues)}
            </p>
          </div>
          <div className="min-w-0">
            <p className="text-muted-foreground text-xs">Lucro</p>
            <p
              className={
                profit === null
                  ? "truncate"
                  : profit >= 0
                    ? "truncate text-xs text-success"
                    : "truncate text-xs text-destructive"
              }
            >
              {profit !== null ? displayCurrency(profit, hideValues) : "—"}
            </p>
          </div>
        </div>
        </div>
      </article>
    </Link>
  );
}

export function VehicleCardSkeleton() {
  return <div className="h-32 rounded-xl border border-white/5 bg-card/50 animate-pulse" />;
}
