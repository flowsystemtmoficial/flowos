import { useMemo } from "react";
import { useQuery } from "convex/react";
import { api } from "@convex/_generated/api";
import { Link } from "wouter";
import { TrendingUp, Wallet, AlertTriangle, HandCoins, Landmark, Package } from "lucide-react";
import { useAuth } from "@/hooks/use-auth";
import { useTodayIso, useCurrentMonthIso } from "@/hooks/use-today-iso";
import { VehicleMonthlyProfitChart } from "@/components/vehicles/VehicleMonthlyProfitChart";
import { ReceivablesProjectionChart } from "@/components/vehicle-sales/ReceivablesProjectionChart";
import { HomePulseStrip } from "@/components/home";
import { displayCurrency } from "@/lib/hideValues";
import { useHideValues } from "@/hooks/use-hide-values";
import { StatCard, profitTone } from "@/components/ui/stat-card";
import { Skeleton } from "@/components/ui/skeleton";
import { Button } from "@/components/ui/button";
import { financeRoutes } from "@/lib/financeRoutes";

function PaymentStatSkeleton() {
  return (
    <div className="rounded-xl border border-white/5 bg-card p-4 space-y-3">
      <Skeleton className="h-4 w-28" />
      <Skeleton className="h-8 w-20" />
      <Skeleton className="h-3 w-32" />
    </div>
  );
}

export function FinanceOverviewSection() {
  const { token } = useAuth();
  const { hideValues } = useHideValues();

  const today = useTodayIso();
  const month = useCurrentMonthIso();
  const nowMs = useMemo(() => Date.now(), [today, month]);

  const stats = useQuery(
    api.vehicles.getDashboardStats,
    token ? { token, nowMs } : "skip",
  );

  const overdueSummary = useQuery(
    api.vehicleInstallments.getOverdueSummary,
    token ? { token, today } : "skip",
  );

  const monthlyPaymentStats = useQuery(
    api.vehicleInstallments.getMonthlyStats,
    token ? { token, month, today } : "skip",
  );

  const receivablesProjection = useQuery(
    api.vehicleInstallments.getReceivablesProjection,
    token ? { token, today } : "skip",
  );

  const paymentsLoading =
    overdueSummary === undefined || monthlyPaymentStats === undefined;

  const pulseMetrics = useMemo(() => {
    if (!stats) return [];

    const emEstoque = stats.emEstoque;
    const vendidos = stats.vendidos;
    const vendidosLabel =
      vendidos === 1 ? "1 veículo" : `${vendidos} veículos`;

    return [
      {
        id: "total-investido",
        label: "Total investido",
        value: displayCurrency(stats.investimentoTotal, hideValues),
        sub: "Soma de todos os custos",
        icon: Landmark,
      },
      {
        id: "estoque",
        label: "Em estoque",
        value:
          emEstoque > 0
            ? displayCurrency(stats.estoque.custos, hideValues)
            : "—",
        sub:
          emEstoque > 0
            ? emEstoque === 1
              ? "1 veículo"
              : `${emEstoque} veículos`
            : "Nenhum veículo em estoque",
        icon: Package,
      },
      {
        id: "lucro-total",
        label: "Lucro total",
        value:
          vendidos > 0
            ? displayCurrency(stats.lucroTotal, hideValues)
            : "—",
        sub: vendidos > 0 ? vendidosLabel : "Nenhum lucro registrado",
        valueClassName: vendidos > 0 ? profitTone(stats.lucroTotal) : undefined,
        icon: TrendingUp,
      },
    ];
  }, [stats, hideValues]);

  return (
    <div className="space-y-8">
      <HomePulseStrip metrics={pulseMetrics} loading={stats === undefined} />

      <VehicleMonthlyProfitChart
        data={
          stats === undefined
            ? undefined
            : (stats.monthlyProfit ?? { history: [], totalInPeriod: 0 })
        }
      />

      <section className="space-y-3">
        <div className="flex items-center justify-between gap-2">
          <h2 className="font-medium">Pagamentos de clientes</h2>
          <Link href={financeRoutes.inadimplencia}>
            <Button variant="outline" size="sm">
              Ver inadimplência
            </Button>
          </Link>
        </div>
        <div className="grid grid-cols-1 lg:grid-cols-3 gap-4">
          {paymentsLoading ? (
            <>
              <PaymentStatSkeleton />
              <PaymentStatSkeleton />
              <PaymentStatSkeleton />
            </>
          ) : (
            <>
              <StatCard
                label="Parcelas em atraso"
                value={String(overdueSummary?.count ?? 0)}
                sub={displayCurrency(overdueSummary?.totalAmount ?? 0, hideValues)}
                icon={AlertTriangle}
                valueClassName={
                  overdueSummary && overdueSummary.count > 0 ? "text-destructive" : ""
                }
              />
              <StatCard
                label="A receber este mês"
                value={displayCurrency(monthlyPaymentStats?.dueThisMonth ?? 0, hideValues)}
                sub={`${monthlyPaymentStats?.dueThisMonthCount ?? 0} parcela(s)`}
                icon={HandCoins}
              />
              <StatCard
                label="Recebido este mês"
                value={displayCurrency(monthlyPaymentStats?.received ?? 0, hideValues)}
                sub={`${monthlyPaymentStats?.receivedCount ?? 0} pagamento(s)`}
                icon={Wallet}
                valueClassName="text-success"
              />
            </>
          )}
        </div>

        <ReceivablesProjectionChart data={receivablesProjection} />
      </section>
    </div>
  );
}
