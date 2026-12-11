import { useQuery } from "convex/react";
import { api } from "@convex/_generated/api";
import { useAuth } from "@/hooks/use-auth";
import { useTodayIso } from "@/hooks/use-today-iso";
import { StatCard, profitTone } from "@/components/ui/stat-card";
import { displayCurrency } from "@/lib/hideValues";
import { useHideValues } from "@/hooks/use-hide-values";
import { CashFlowChart } from "./CashFlowChart";
import { ArrowDownLeft, ArrowUpRight, Scale } from "lucide-react";
import { Skeleton } from "@/components/ui/skeleton";

export function CashFlowSection() {
  const { token } = useAuth();
  const { hideValues } = useHideValues();
  const today = useTodayIso();

  const data = useQuery(
    api.finance.getCashFlow,
    token ? { token, today } : "skip",
  );

  const loading = data === undefined;

  return (
    <div className="space-y-6">
      {loading ? (
        <div className="grid grid-cols-1 sm:grid-cols-3 gap-4">
          <Skeleton className="h-24 rounded-xl" />
          <Skeleton className="h-24 rounded-xl" />
          <Skeleton className="h-24 rounded-xl" />
        </div>
      ) : (
        <div className="grid grid-cols-1 sm:grid-cols-3 gap-4">
          <StatCard
            label="Total de entradas"
            value={displayCurrency(data.totalInflows, hideValues)}
            sub="Pagamentos recebidos"
            icon={ArrowDownLeft}
            valueClassName="text-success"
          />
          <StatCard
            label="Total de saídas"
            value={displayCurrency(data.totalOutflows, hideValues)}
            sub="Custos de veículos"
            icon={ArrowUpRight}
            valueClassName="text-destructive"
          />
          <StatCard
            label="Saldo líquido"
            value={displayCurrency(data.totalNet, hideValues)}
            sub="Entradas − saídas"
            icon={Scale}
            valueClassName={profitTone(data.totalNet)}
          />
        </div>
      )}

      <CashFlowChart data={data} />
    </div>
  );
}
