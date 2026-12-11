import { useQuery } from "convex/react";
import { api } from "@convex/_generated/api";
import type { Doc } from "@convex/_generated/dataModel";
import { format } from "date-fns";
import { ptBR } from "date-fns/locale";
import { Link } from "wouter";
import { useAuth } from "@/hooks/use-auth";
import { useTodayIso } from "@/hooks/use-today-iso";
import { Badge } from "@/components/ui/badge";
import { Skeleton } from "@/components/ui/skeleton";
import { displayCurrency } from "@/lib/hideValues";
import { useHideValues } from "@/hooks/use-hide-values";
import { formatInstallmentLabel, type InstallmentStatus } from "@/lib/vehicleSales";
import { InstallmentActionsMenu } from "./InstallmentActionsMenu";
import { StatCard } from "@/components/ui/stat-card";
import { AlertTriangle } from "lucide-react";

function formatDueDate(iso: string) {
  const [y, m, d] = iso.split("-").map(Number);
  return format(new Date(y, m - 1, d), "dd/MM/yyyy", { locale: ptBR });
}

export function AgingSection() {
  const { token } = useAuth();
  const { hideValues } = useHideValues();
  const today = useTodayIso();

  const report = useQuery(
    api.finance.getAgingReport,
    token ? { token, today } : "skip",
  );

  const installmentDocs: Doc<"vehicleInstallments">[] = report?.installmentDocs ?? [];

  const loading = report === undefined;

  return (
    <div className="space-y-6">
      {loading ? (
        <div className="grid grid-cols-2 lg:grid-cols-4 gap-3">
          {Array.from({ length: 4 }).map((_, i) => (
            <Skeleton key={i} className="h-24 rounded-xl" />
          ))}
        </div>
      ) : (
        <>
          <StatCard
            label="Total em atraso"
            value={displayCurrency(report.totalOverdue, hideValues)}
            sub={`${report.totalCount} parcela(s) · ${report.buckets.reduce((s, b) => s + b.count, 0)} no aging`}
            icon={AlertTriangle}
            valueClassName={report.totalCount > 0 ? "text-destructive" : undefined}
          />

          <div className="grid grid-cols-2 lg:grid-cols-4 gap-3">
            {report.buckets.map((bucket) => (
              <div
                key={bucket.id}
                className="rounded-2xl border border-card-border bg-card p-4 card-accent-top"
              >
                <p className="text-xs text-muted-foreground font-medium uppercase tracking-wide">
                  {bucket.label}
                </p>
                <p className="text-2xl font-semibold mt-1">{bucket.count}</p>
                <p className="text-sm text-muted-foreground mt-0.5">
                  {displayCurrency(bucket.totalAmount, hideValues)}
                </p>
              </div>
            ))}
          </div>
        </>
      )}

      {loading ? (
        <Skeleton className="h-48 w-full rounded-xl" />
      ) : report.installments.length === 0 ? (
        <div className="rounded-xl border border-dashed border-border py-12 text-center text-sm text-muted-foreground">
          Nenhuma parcela em atraso.
        </div>
      ) : (
        <div className="max-w-full overflow-x-auto rounded-xl border">
          <table className="w-full text-sm">
            <thead>
              <tr className="border-b bg-muted/40 text-left">
                <th className="px-3 py-2 font-medium">Parcela</th>
                <th className="px-3 py-2 font-medium">Cliente</th>
                <th className="px-3 py-2 font-medium">Veículo</th>
                <th className="px-3 py-2 font-medium">Vencimento</th>
                <th className="px-3 py-2 font-medium">Dias</th>
                <th className="px-3 py-2 font-medium">Valor</th>
                <th className="px-3 py-2 font-medium">Faixa</th>
                <th className="px-3 py-2 font-medium">Ações</th>
              </tr>
            </thead>
            <tbody>
              {report.installments.map((row) => {
                const doc = installmentDocs.find((d) => d._id === row.installmentId);
                if (!doc) return null;
                const bucketLabel =
                  report.buckets.find((b) => b.id === row.bucketId)?.label ?? row.bucketId;

                return (
                  <tr key={row.installmentId} className="border-b last:border-0">
                    <td className="px-3 py-2 whitespace-nowrap">
                      {formatInstallmentLabel(row.installmentNumber)}
                    </td>
                    <td className="px-3 py-2">
                      <Link
                        href={`/clientes/${row.clientId}`}
                        className="text-primary hover:underline"
                      >
                        {row.clientName}
                      </Link>
                    </td>
                    <td className="px-3 py-2">
                      <Link
                        href={`/veiculo/${row.vehicleId}`}
                        className="text-primary hover:underline"
                      >
                        {row.vehicleLabel}
                      </Link>
                    </td>
                    <td className="px-3 py-2 whitespace-nowrap">
                      {formatDueDate(row.dueDate)}
                    </td>
                    <td className="px-3 py-2 text-destructive font-medium">
                      {row.daysOverdue}d
                    </td>
                    <td className="px-3 py-2 whitespace-nowrap">
                      {displayCurrency(row.expectedAmount, hideValues)}
                    </td>
                    <td className="px-3 py-2">
                      <Badge variant="destructive">{bucketLabel}</Badge>
                    </td>
                    <td className="px-3 py-2">
                      <InstallmentActionsMenu
                        installment={doc}
                        derivedStatus={"late" as InstallmentStatus}
                        clientPhone={row.clientPhone}
                        allInstallments={installmentDocs}
                      />
                    </td>
                  </tr>
                );
              })}
            </tbody>
          </table>
        </div>
      )}
    </div>
  );
}
