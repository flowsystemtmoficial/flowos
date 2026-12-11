import { useMemo, useState } from "react";
import { usePaginatedQuery } from "convex/react";
import { api } from "@convex/_generated/api";
import { format } from "date-fns";
import { ptBR } from "date-fns/locale";
import { Link } from "wouter";
import { useAuth } from "@/hooks/use-auth";
import { useTodayIso } from "@/hooks/use-today-iso";
import { Badge } from "@/components/ui/badge";
import { Button } from "@/components/ui/button";
import {
  Select,
  SelectContent,
  SelectItem,
  SelectTrigger,
  SelectValue,
} from "@/components/ui/select";
import { Skeleton } from "@/components/ui/skeleton";
import { displayCurrency } from "@/lib/hideValues";
import { useHideValues } from "@/hooks/use-hide-values";
import { VEHICLE_SALE_STATUS_LABELS } from "@/lib/vehicleSales";

type SaleStatusFilter = "all" | "active" | "completed" | "cancelled";

function formatSaleDate(ms: number) {
  return format(new Date(ms), "dd/MM/yyyy", { locale: ptBR });
}

function saleStatusVariant(
  status: "active" | "completed" | "cancelled",
): "default" | "secondary" | "outline" {
  switch (status) {
    case "active":
      return "default";
    case "completed":
      return "secondary";
    default:
      return "outline";
  }
}

export function ContractsSection() {
  const { token } = useAuth();
  const { hideValues } = useHideValues();
  const today = useTodayIso();
  const [statusFilter, setStatusFilter] = useState<SaleStatusFilter>("active");

  const listArgs = useMemo(() => {
    if (!token) return "skip" as const;
    return {
      token,
      today,
      status: statusFilter === "all" ? undefined : statusFilter,
    };
  }, [token, today, statusFilter]);

  const { results, status, loadMore } = usePaginatedQuery(
    api.finance.listSalesByAgency,
    listArgs,
    { initialNumItems: 20 },
  );

  const loading = results === undefined;

  return (
    <div className="space-y-4">
      <Select
        value={statusFilter}
        onValueChange={(v) => setStatusFilter(v as SaleStatusFilter)}
      >
        <SelectTrigger className="w-full sm:w-48">
          <SelectValue placeholder="Status do contrato" />
        </SelectTrigger>
        <SelectContent>
          <SelectItem value="all">Todos</SelectItem>
          <SelectItem value="active">Ativos</SelectItem>
          <SelectItem value="completed">Quitados</SelectItem>
          <SelectItem value="cancelled">Cancelados</SelectItem>
        </SelectContent>
      </Select>

      {loading ? (
        <div className="grid gap-3 sm:grid-cols-2">
          <Skeleton className="h-36 rounded-2xl" />
          <Skeleton className="h-36 rounded-2xl" />
        </div>
      ) : results.length === 0 ? (
        <div className="rounded-xl border border-dashed border-border py-12 text-center text-sm text-muted-foreground">
          Nenhum contrato encontrado.
        </div>
      ) : (
        <div className="grid gap-3 sm:grid-cols-2">
          {results.map((sale) => (
            <div
              key={sale._id}
              className="rounded-2xl border border-card-border bg-card p-4 space-y-3 card-accent-top"
            >
              <div className="flex items-start justify-between gap-2">
                <div className="min-w-0">
                  <p className="font-medium truncate">{sale.clientName}</p>
                  <p className="text-sm text-muted-foreground truncate">
                    {sale.vehicleName} · {sale.vehiclePlate}
                  </p>
                </div>
                <Badge variant={saleStatusVariant(sale.status)}>
                  {VEHICLE_SALE_STATUS_LABELS[sale.status]}
                </Badge>
              </div>

              <div className="grid grid-cols-2 gap-2 text-sm">
                <div>
                  <p className="text-muted-foreground text-xs">Valor total</p>
                  <p className="font-semibold">
                    {displayCurrency(sale.totalAmount, hideValues)}
                  </p>
                </div>
                <div>
                  <p className="text-muted-foreground text-xs">Saldo</p>
                  <p className="font-semibold">
                    {displayCurrency(sale.summary.balance, hideValues)}
                  </p>
                </div>
                <div>
                  <p className="text-muted-foreground text-xs">Progresso</p>
                  <p className="font-semibold">{sale.summary.progressPercent}%</p>
                </div>
                <div>
                  <p className="text-muted-foreground text-xs">Venda</p>
                  <p className="font-semibold">{formatSaleDate(sale.saleDate)}</p>
                </div>
              </div>

              <div className="flex gap-2 pt-1">
                <Link href={`/clientes/${sale.clientId}`}>
                  <Button variant="outline" size="sm">
                    Cliente
                  </Button>
                </Link>
                {!sale.vehicleMissing && (
                  <Link href={`/veiculo/${sale.vehicleId}`}>
                    <Button variant="outline" size="sm">
                      Veículo
                    </Button>
                  </Link>
                )}
              </div>
            </div>
          ))}
        </div>
      )}

      {status === "CanLoadMore" && (
        <div className="flex justify-center pt-2">
          <Button variant="outline" onClick={() => loadMore(20)}>
            Carregar mais
          </Button>
        </div>
      )}
    </div>
  );
}
