import {
  Bar,
  BarChart,
  Cell,
  ResponsiveContainer,
  Tooltip,
  XAxis,
  YAxis,
} from "recharts";
import { Skeleton } from "@/components/ui/skeleton";
import { displayCurrency } from "@/lib/hideValues";
import { useHideValues } from "@/hooks/use-hide-values";

export type MonthlyProfitData = {
  history: Array<{
    month: string;
    label: string;
    profit: number;
    soldCount: number;
    isCurrent: boolean;
  }>;
  totalInPeriod: number;
};

type Props = {
  data: MonthlyProfitData | undefined;
};

type ChartRow = {
  name: string;
  profit: number;
  soldCount: number;
  isCurrent: boolean;
};

function ProfitTooltip({
  active,
  payload,
  hideValues,
}: {
  active?: boolean;
  payload?: { value: number; payload: ChartRow }[];
  hideValues: boolean;
}) {
  if (!active || !payload?.length) return null;
  const row = payload[0].payload;
  return (
    <div className="rounded-xl border border-border bg-card p-2.5 shadow-lg">
      <p className="text-[10px] font-semibold uppercase tracking-wider text-muted-foreground mb-1">
        {row.name}
        {row.isCurrent ? " · atual" : ""}
      </p>
      <p
        className={`text-sm font-semibold ${
          row.profit > 0 ? "text-success" : row.profit < 0 ? "text-destructive" : ""
        }`}
      >
        {displayCurrency(row.profit, hideValues)}
      </p>
      <p className="text-xs text-muted-foreground mt-0.5">
        {row.soldCount} venda{row.soldCount !== 1 ? "s" : ""}
      </p>
    </div>
  );
}

function barColor(profit: number): string {
  if (profit > 0) return "#22c55e";
  if (profit < 0) return "#ef4444";
  return "#5A6070";
}

export function VehicleMonthlyProfitChart({ data }: Props) {
  const { hideValues } = useHideValues();

  if (data === undefined) {
    return (
      <section className="rounded-xl border border-card-border bg-card p-5 space-y-4">
        <Skeleton className="h-5 w-40" />
        <Skeleton className="h-[240px] w-full rounded-lg" />
      </section>
    );
  }

  const chartData: ChartRow[] = data.history.map((row) => ({
    name: row.label,
    profit: row.profit,
    soldCount: row.soldCount,
    isCurrent: row.isCurrent,
  }));

  const hasSales = chartData.some((row) => row.soldCount > 0);

  return (
    <section className="rounded-xl border border-card-border bg-card p-5 space-y-4">
      <div className="flex flex-col sm:flex-row sm:items-end sm:justify-between gap-1">
        <div>
          <h2 className="font-medium">Lucro mensal</h2>
          <p className="text-sm text-muted-foreground">Últimos 12 meses por data de venda</p>
        </div>
        <p
          className={`text-lg font-semibold ${
            data.totalInPeriod > 0
              ? "text-success"
              : data.totalInPeriod < 0
                ? "text-destructive"
                : ""
          }`}
        >
          {displayCurrency(data.totalInPeriod, hideValues)}
          <span className="text-xs font-normal text-muted-foreground ml-1.5">no período</span>
        </p>
      </div>

      {!hasSales ? (
        <div className="flex h-[200px] items-center justify-center rounded-lg border border-dashed border-border text-sm text-muted-foreground">
          Nenhuma venda registrada neste período
        </div>
      ) : (
        <div className="h-[240px] w-full min-h-[240px]">
          <ResponsiveContainer width="100%" height={240}>
            <BarChart data={chartData} margin={{ top: 8, right: 8, left: 0, bottom: 0 }}>
              <XAxis
                dataKey="name"
                tick={{ fill: "#5A6070", fontSize: 10, fontWeight: 600 }}
                interval={0}
                angle={-45}
                textAnchor="end"
                height={48}
              />
              <YAxis
                hide={hideValues}
                tick={{ fill: "#5A6070", fontSize: 9 }}
                tickFormatter={(v) =>
                  hideValues
                    ? ""
                    : Math.abs(v) >= 1000
                      ? `R$ ${(v / 1000).toFixed(0)}k`
                      : `R$ ${v}`
                }
                width={56}
              />
              <Tooltip
                content={<ProfitTooltip hideValues={hideValues} />}
                cursor={{ fill: "rgba(255,255,255,0.04)" }}
              />
              <Bar dataKey="profit" radius={[4, 4, 0, 0]} maxBarSize={36}>
                {chartData.map((row) => (
                  <Cell key={row.name} fill={barColor(row.profit)} />
                ))}
              </Bar>
            </BarChart>
          </ResponsiveContainer>
        </div>
      )}
    </section>
  );
}
