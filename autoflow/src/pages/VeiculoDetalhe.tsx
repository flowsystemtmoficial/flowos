import { useState, type ReactNode } from "react";
import { useQuery, useMutation } from "convex/react";
import { api } from "@convex/_generated/api";
import type { Id } from "@convex/_generated/dataModel";
import { useAuth } from "@/hooks/use-auth";
import { useRoute, Link } from "wouter";
import { listHrefForVehicle } from "@/lib/vehicleRoutes";
import { format } from "date-fns";
import { ptBR } from "date-fns/locale";
import {
  ArrowLeft,
  Pencil,
  Trash2,
  HandCoins,
  Bike,
  Car,
  TrendingUp,
  Wallet,
  Package,
  Info,
  Receipt,
  StickyNote,
} from "lucide-react";
import { useTodayIso } from "@/hooks/use-today-iso";
import { VehicleSaleFormDialog } from "@/components/vehicle-sales/VehicleSaleFormDialog";
import { SaleEditDialog } from "@/components/vehicle-sales/SaleEditDialog";
import { SaleSummaryCard } from "@/components/vehicle-sales/SaleSummaryCard";
import { InstallmentTable } from "@/components/vehicle-sales/InstallmentTable";
import { Button } from "@/components/ui/button";
import { Badge } from "@/components/ui/badge";
import { Skeleton } from "@/components/ui/skeleton";
import {
  Card,
  CardContent,
  CardHeader,
  CardTitle,
} from "@/components/ui/card";
import { StatCard, profitTone } from "@/components/ui/stat-card";
import { useToast } from "@/hooks/use-toast";
import { cn } from "@/lib/utils";
import { displayCurrency } from "@/lib/hideValues";
import { useHideValues } from "@/hooks/use-hide-values";
import {
  VEHICLE_SOURCE_TYPE_LABELS,
  VEHICLE_STATUS_LABELS,
  VEHICLE_TYPE_LABELS,
} from "@/lib/vehicles";
import { VehicleFormDialog } from "@/components/vehicles/VehicleFormDialog";
import { VehicleCostTable } from "@/components/vehicles/VehicleCostTable";
import { isBundledOrPublicImageSrc } from "@/lib/imageSrc";

function formatDate(ms?: number) {
  if (!ms) return "—";
  return format(new Date(ms), "dd/MM/yyyy", { locale: ptBR });
}

function SectionCard({
  icon: Icon,
  title,
  action,
  children,
  className,
}: {
  icon: typeof Info;
  title: string;
  action?: ReactNode;
  children: ReactNode;
  className?: string;
}) {
  return (
    <Card className={cn("w-full max-w-full min-w-0 overflow-hidden border-card-border shadow-card rounded-2xl", className)}>
      <CardHeader className="flex flex-row flex-wrap items-center justify-between gap-2 space-y-0 px-4 pb-4 pt-4 sm:px-6 sm:pt-6">
        <CardTitle className="flex min-w-0 items-center gap-2 text-base font-medium">
          <Icon className="h-4 w-4 text-primary shrink-0" />
          {title}
        </CardTitle>
        {action}
      </CardHeader>
      <CardContent className="min-w-0 px-4 pb-4 sm:px-6 sm:pb-6">{children}</CardContent>
    </Card>
  );
}

function LoadingSkeleton() {
  return (
    <div className="w-full min-w-0 max-w-5xl mx-auto space-y-6 overflow-x-hidden">
      <Skeleton className="h-9 w-32" />
      <Skeleton className="h-72 w-full rounded-2xl" />
      <div className="grid grid-cols-2 lg:grid-cols-4 gap-4">
        {Array.from({ length: 4 }).map((_, i) => (
          <Skeleton key={i} className="h-24 rounded-xl" />
        ))}
      </div>
      <div className="grid lg:grid-cols-2 gap-6">
        <Skeleton className="h-48 rounded-2xl" />
        <Skeleton className="h-48 rounded-2xl" />
      </div>
      <Skeleton className="h-64 rounded-2xl" />
    </div>
  );
}

export default function VeiculoDetalhe() {
  const [, params] = useRoute("/veiculo/:id");
  const vehicleId = params?.id as Id<"vehicles"> | undefined;
  const { token } = useAuth();
  const { toast } = useToast();
  const { hideValues } = useHideValues();
  const removeVehicle = useMutation(api.vehicles.remove);
  const [editOpen, setEditOpen] = useState(false);
  const [saleOpen, setSaleOpen] = useState(false);
  const [saleEditOpen, setSaleEditOpen] = useState(false);
  const today = useTodayIso();

  const vehicle = useQuery(
    api.vehicles.getById,
    token && vehicleId ? { token, vehicleId } : "skip",
  );

  const costs = useQuery(
    api.vehicleCosts.listByVehicle,
    token && vehicleId && vehicle ? { token, vehicleId } : "skip",
  );

  const sale = useQuery(
    api.vehicleSales.getByVehicle,
    token && vehicleId && vehicle ? { token, vehicleId, today } : "skip",
  );

  const installments = useQuery(
    api.vehicleInstallments.listByVehicle,
    token && vehicleId && sale ? { token, vehicleId, today } : "skip",
  );

  const buyer = useQuery(
    api.clients.getById,
    token && sale?.clientId ? { token, clientId: sale.clientId, today } : "skip",
  );

  const isStorageId =
    vehicle?.photoStorageId &&
    !isBundledOrPublicImageSrc(vehicle.photoStorageId as string);
  const signedUrl = useQuery(
    api.auth.getFileUrl,
    isStorageId && token ? { token, storageId: vehicle.photoStorageId as string } : "skip",
  );

  const handleDelete = async () => {
    if (!token || !vehicleId || !confirm("Excluir este veículo e todos os custos?")) return;
    try {
      await removeVehicle({ token, vehicleId });
      toast({ title: "Veículo excluído" });
      window.history.back();
    } catch (e) {
      toast({
        title: "Erro",
        description: e instanceof Error ? e.message : "Tente novamente",
        variant: "destructive",
      });
    }
  };

  if (vehicle === undefined) {
    return <LoadingSkeleton />;
  }

  if (!vehicle) {
    return (
      <div className="p-8 text-center text-muted-foreground">Veículo não encontrado</div>
    );
  }

  const { finance } = vehicle;
  const listHref = listHrefForVehicle(vehicle);
  const TypeIcon = vehicle.vehicleType === "moto" ? Bike : Car;

  return (
    <div className="w-full min-w-0 max-w-5xl mx-auto space-y-6 overflow-x-hidden">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <Link href={listHref}>
          <Button variant="ghost" size="sm">
            <ArrowLeft className="w-4 h-4 mr-2" />
            Voltar
          </Button>
        </Link>
        <div className="flex flex-wrap gap-2 shrink-0">
          <Button variant="outline" size="sm" onClick={() => setEditOpen(true)}>
            <Pencil className="w-4 h-4 sm:mr-2" />
            <span className="hidden sm:inline">Editar veículo</span>
          </Button>
          <Button variant="outline" size="sm" onClick={handleDelete} className="text-destructive hover:text-destructive">
            <Trash2 className="w-4 h-4 sm:mr-2" />
            <span className="hidden sm:inline">Excluir</span>
          </Button>
        </div>
      </div>

      <Card className="w-full max-w-full min-w-0 overflow-hidden border-card-border shadow-card rounded-2xl">
        {isStorageId ? (
          signedUrl ? (
            <img
              src={signedUrl}
              alt={vehicle.name}
              className="w-full aspect-video object-cover"
            />
          ) : (
            <Skeleton className="w-full aspect-video" />
          )
        ) : (
          <div className="flex aspect-video items-center justify-center bg-muted/20 border-b border-card-border">
            <div className="flex h-16 w-16 items-center justify-center rounded-full bg-primary/10 text-primary">
              <TypeIcon className="h-8 w-8" />
            </div>
          </div>
        )}
        <CardContent className="min-w-0 space-y-3 p-4 sm:p-6">
          <div className="flex flex-wrap items-center gap-2">
            <h1 className="min-w-0 break-words font-display text-2xl font-semibold">{vehicle.name}</h1>
            <Badge
              variant="secondary"
              className={cn(
                vehicle.status === "vendido"
                  ? "bg-success/15 text-success border-success/30"
                  : "bg-muted text-foreground border-card-border",
              )}
            >
              {VEHICLE_STATUS_LABELS[vehicle.status]}
            </Badge>
            <Badge variant="outline">
              {VEHICLE_TYPE_LABELS[vehicle.vehicleType]}
            </Badge>
          </div>
          <p className="break-words text-muted-foreground">
            {vehicle.plateOrChassis} · {vehicle.sourceName}
          </p>
        </CardContent>
      </Card>

      <div className="grid min-w-0 grid-cols-2 lg:grid-cols-4 gap-2 sm:gap-4">
        <StatCard
          label="FIPE"
          value={
            vehicle.fipeValue !== undefined
              ? displayCurrency(vehicle.fipeValue, hideValues)
              : "—"
          }
          icon={TrendingUp}
        />
        <StatCard
          label="Custo total"
          value={displayCurrency(finance.totalCost, hideValues)}
          icon={Wallet}
        />
        <StatCard
          label="Preço da venda"
          value={
            vehicle.salePrice !== undefined
              ? displayCurrency(vehicle.salePrice, hideValues)
              : "—"
          }
          icon={HandCoins}
        />
        <StatCard
          label="Lucro"
          value={
            finance.profit !== null
              ? displayCurrency(finance.profit, hideValues)
              : "—"
          }
          icon={Package}
          valueClassName={profitTone(finance.profit)}
        />
      </div>

      <div className="min-w-0 space-y-6">
        <div className="grid min-w-0 lg:grid-cols-2 gap-6">
          <SectionCard icon={Info} title="Identificação">
            <dl className="grid min-w-0 grid-cols-1 gap-3 sm:grid-cols-2 sm:gap-4 text-sm">
              <div className="min-w-0">
                <dt className="text-muted-foreground">Origem</dt>
                <dd className="mt-0.5 break-words font-medium">
                  {VEHICLE_SOURCE_TYPE_LABELS[vehicle.sourceType]}
                </dd>
              </div>
              <div className="min-w-0">
                <dt className="text-muted-foreground">
                  {vehicle.sourceType === "leilao" ? "Leilão" : "Fornecedor"}
                </dt>
                <dd className="mt-0.5 break-words font-medium">{vehicle.sourceName}</dd>
              </div>
              <div className="min-w-0">
                <dt className="text-muted-foreground">Compra</dt>
                <dd className="mt-0.5 break-words font-medium">{formatDate(vehicle.purchaseDate)}</dd>
              </div>
              <div className="min-w-0">
                <dt className="text-muted-foreground">Venda</dt>
                <dd className="mt-0.5 break-words font-medium">{formatDate(vehicle.saleDate)}</dd>
              </div>
            </dl>
          </SectionCard>

          <SectionCard icon={Receipt} title="Custos">
            {costs ? (
              <VehicleCostTable vehicleId={vehicle._id} items={costs} />
            ) : (
              <Skeleton className="h-32 w-full" />
            )}
          </SectionCard>
        </div>

        {vehicle.notes && (
          <SectionCard icon={StickyNote} title="Observações">
            <p className="text-sm text-muted-foreground whitespace-pre-wrap">
              {vehicle.notes}
            </p>
          </SectionCard>
        )}

        <SectionCard
          icon={HandCoins}
          title="Venda e pagamentos"
          action={
            !sale ? (
              <Button size="sm" onClick={() => setSaleOpen(true)}>
                <HandCoins className="w-4 h-4 mr-2" />
                Registrar venda
              </Button>
            ) : undefined
          }
        >
          {sale === undefined ? (
            <Skeleton className="h-24 w-full" />
          ) : sale ? (
            <div className="min-w-0 space-y-4">
              <SaleSummaryCard
                clientId={sale.clientId}
                clientName={sale.clientName}
                vehicleName={sale.vehicleName}
                vehiclePlate={sale.vehiclePlate}
                status={sale.status}
                summary={sale.summary}
                onEditTotal={() => setSaleEditOpen(true)}
              />
              {installments ? (
                <InstallmentTable
                  installments={installments}
                  clientPhone={buyer?.phone}
                />
              ) : (
                <Skeleton className="h-32 w-full" />
              )}
            </div>
          ) : (
            <p className="text-sm text-muted-foreground">
              Nenhuma venda registrada para este veículo.
            </p>
          )}
        </SectionCard>
      </div>

      <VehicleFormDialog
        open={editOpen}
        onOpenChange={setEditOpen}
        vehicleId={vehicle._id}
        initial={vehicle}
      />

      {vehicleId && sale && installments && (
        <SaleEditDialog
          sale={sale}
          installments={installments}
          open={saleEditOpen}
          onOpenChange={setSaleEditOpen}
        />
      )}

      {vehicleId && (
        <VehicleSaleFormDialog
          vehicleId={vehicleId}
          defaultTotalAmount={vehicle.salePrice}
          open={saleOpen}
          onOpenChange={setSaleOpen}
        />
      )}
    </div>
  );
}
