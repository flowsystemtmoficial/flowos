import { Link } from "wouter";
import type { Id } from "@convex/_generated/dataModel";
import { displayCurrency, displayPercent } from "@/lib/hideValues";
import { useHideValues } from "@/hooks/use-hide-values";
import { Progress } from "@/components/ui/progress";
import { VEHICLE_SALE_STATUS_LABELS } from "@/lib/vehicleSales";
import { Badge } from "@/components/ui/badge";
import { User, Pencil } from "lucide-react";
import { cn } from "@/lib/utils";
import { Button } from "@/components/ui/button";

type SaleSummary = {
  totalExpected: number;
  totalPaid: number;
  balance: number;
  pendingCount: number;
  overdueCount: number;
  progressPercent: number;
};

type SaleSummaryCardProps = {
  clientName: string;
  clientId?: Id<"clients">;
  vehicleName: string;
  vehiclePlate: string;
  status: keyof typeof VEHICLE_SALE_STATUS_LABELS;
  summary: SaleSummary;
  onEditTotal?: () => void;
  canEditTotal?: boolean;
};

export function SaleSummaryCard({
  clientName,
  clientId,
  vehicleName,
  vehiclePlate,
  status,
  summary,
  onEditTotal,
  canEditTotal = true,
}: SaleSummaryCardProps) {
  const { hideValues } = useHideValues();

  return (
    <div className="min-w-0 max-w-full overflow-hidden rounded-xl border border-card-border bg-card shadow-card p-4 space-y-4">
      <div className="flex flex-wrap items-start justify-between gap-2">
        <div className="flex min-w-0 items-start gap-3">
          <div className="flex h-9 w-9 shrink-0 items-center justify-center rounded-lg bg-primary/10 text-primary">
            <User className="h-4 w-4" />
          </div>
          <div className="min-w-0">
            <p className="text-sm text-muted-foreground">Comprador</p>
            {clientId ? (
              <Link
                href={`/clientes/${clientId}`}
                className="font-medium text-primary hover:underline"
              >
                {clientName}
              </Link>
            ) : (
              <p className="font-medium">{clientName}</p>
            )}
            <p className="mt-1 break-words text-sm text-muted-foreground">
              {vehicleName} · {vehiclePlate}
            </p>
          </div>
        </div>
        <Badge
          variant="secondary"
          className={cn(
            status === "completed" &&
              "bg-success/15 text-success border-success/30",
          )}
        >
          {VEHICLE_SALE_STATUS_LABELS[status]}
        </Badge>
      </div>

      <div className="grid min-w-0 grid-cols-2 gap-2 sm:grid-cols-4 sm:gap-3 text-sm">
        <div className="min-w-0">
          <p className="text-muted-foreground">Total</p>
          <div className="flex items-center gap-1">
            <p className="truncate font-medium">
              {displayCurrency(summary.totalExpected, hideValues)}
            </p>
            {onEditTotal && canEditTotal && (
              <Button
                type="button"
                variant="ghost"
                size="icon"
                className="h-7 w-7 shrink-0 text-muted-foreground hover:text-foreground"
                onClick={onEditTotal}
                aria-label="Editar valor da venda"
              >
                <Pencil className="h-3.5 w-3.5" />
              </Button>
            )}
          </div>
        </div>
        <div className="min-w-0">
          <p className="text-muted-foreground">Pago</p>
          <p className="truncate font-medium text-success">
            {displayCurrency(summary.totalPaid, hideValues)}
          </p>
        </div>
        <div className="min-w-0">
          <p className="text-muted-foreground">Saldo</p>
          <p className="truncate font-medium">
            {displayCurrency(summary.balance, hideValues)}
          </p>
        </div>
        <div className="min-w-0">
          <p className="text-muted-foreground">Em atraso</p>
          <p
            className={cn(
              "truncate font-medium",
              summary.overdueCount > 0 && "text-destructive",
            )}
          >
            {summary.overdueCount}
          </p>
        </div>
      </div>

      <div className="space-y-1">
        <div className="flex justify-between text-xs text-muted-foreground">
          <span>Progresso do pagamento</span>
          <span>{displayPercent(summary.progressPercent, hideValues)}</span>
        </div>
        <Progress value={summary.progressPercent} className="h-2" />
      </div>
    </div>
  );
}
