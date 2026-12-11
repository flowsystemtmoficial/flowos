import { useMemo, useState } from "react";
import { usePaginatedQuery } from "convex/react";
import { api } from "@convex/_generated/api";
import type { Doc } from "@convex/_generated/dataModel";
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
import {
  formatInstallmentLabel,
  INSTALLMENT_STATUS_LABELS,
  installmentStatusBadgeVariant,
  type InstallmentStatus,
} from "@/lib/vehicleSales";
import { InstallmentActionsMenu } from "./InstallmentActionsMenu";

type StatusFilter = "all" | "pending" | "late" | "paid";

function formatDueDate(iso: string) {
  const [y, m, d] = iso.split("-").map(Number);
  return format(new Date(y, m - 1, d), "dd/MM/yyyy", { locale: ptBR });
}

function toInstallmentDoc(
  row: Doc<"vehicleInstallments"> & { derivedStatus: InstallmentStatus },
): Doc<"vehicleInstallments"> {
  return {
    ...row,
    status: row.derivedStatus,
  };
}

export function InstallmentsSection() {
  const { token } = useAuth();
  const { hideValues } = useHideValues();
  const today = useTodayIso();
  const [statusFilter, setStatusFilter] = useState<StatusFilter>("all");
  const [dueMonth, setDueMonth] = useState<string>("");

  const listArgs = useMemo(() => {
    if (!token) return "skip" as const;
    return {
      token,
      today,
      status: statusFilter === "all" ? undefined : statusFilter,
      dueMonth: dueMonth || undefined,
    };
  }, [token, today, statusFilter, dueMonth]);

  const { results, status, loadMore } = usePaginatedQuery(
    api.finance.listInstallmentsByAgency,
    listArgs,
    { initialNumItems: 25 },
  );

  const installmentDocs = useMemo(
    () => results?.map((row) => toInstallmentDoc(row)) ?? [],
    [results],
  );

  const loading = results === undefined;

  return (
    <div className="space-y-4">
      <div className="flex flex-col sm:flex-row gap-3">
        <Select
          value={statusFilter}
          onValueChange={(v) => setStatusFilter(v as StatusFilter)}
        >
          <SelectTrigger className="w-full sm:w-44">
            <SelectValue placeholder="Status" />
          </SelectTrigger>
          <SelectContent>
            <SelectItem value="all">Todos os status</SelectItem>
            <SelectItem value="pending">Pendentes</SelectItem>
            <SelectItem value="late">Atrasadas</SelectItem>
            <SelectItem value="paid">Pagas</SelectItem>
          </SelectContent>
        </Select>
        <input
          type="month"
          value={dueMonth}
          onChange={(e) => setDueMonth(e.target.value)}
          className="flex h-10 w-full sm:w-44 rounded-md border border-input bg-background px-3 py-2 text-sm"
          aria-label="Filtrar por mês de vencimento"
        />
        {dueMonth && (
          <Button variant="ghost" size="sm" onClick={() => setDueMonth("")}>
            Limpar mês
          </Button>
        )}
      </div>

      {loading ? (
        <div className="space-y-2">
          <Skeleton className="h-12 w-full" />
          <Skeleton className="h-12 w-full" />
          <Skeleton className="h-12 w-full" />
        </div>
      ) : results.length === 0 ? (
        <div className="rounded-xl border border-dashed border-border py-12 text-center text-sm text-muted-foreground">
          Nenhuma parcela encontrada com os filtros selecionados.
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
                <th className="px-3 py-2 font-medium">Valor</th>
                <th className="px-3 py-2 font-medium">Status</th>
                <th className="px-3 py-2 font-medium">Ações</th>
              </tr>
            </thead>
            <tbody>
              {results.map((row) => {
                const derived = row.derivedStatus as InstallmentStatus;
                const doc = toInstallmentDoc(row);
                return (
                  <tr key={row._id} className="border-b last:border-0">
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
                    <td className="px-3 py-2 whitespace-nowrap">
                      {displayCurrency(row.expectedAmount, hideValues)}
                    </td>
                    <td className="px-3 py-2">
                      <Badge variant={installmentStatusBadgeVariant(derived)}>
                        {INSTALLMENT_STATUS_LABELS[derived]}
                      </Badge>
                    </td>
                    <td className="px-3 py-2">
                      <InstallmentActionsMenu
                        installment={doc}
                        derivedStatus={derived}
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

      {status === "CanLoadMore" && (
        <div className="flex justify-center pt-2">
          <Button variant="outline" onClick={() => loadMore(25)}>
            Carregar mais
          </Button>
        </div>
      )}
      {status === "LoadingMore" && (
        <p className="text-center text-sm text-muted-foreground">Carregando...</p>
      )}
    </div>
  );
}
