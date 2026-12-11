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

export type ReceivablesProjectionData = {
  history: Array<{
    month: string;
    label: string;
    amount: number;
    count: number;
    isCurrent: boolean;
  }>;
  totalInPeriod: number;
  overdueRolledIntoCurrent: number;
};

type Props = {
  data: ReceivablesProjectionData | undefined;
};

type ChartRow = {
  name: string;
  amount: number;
  count: number;
  isCurrent: boolean;
};

const PRIMARY_BAR = "#3b82f6";
const CURRENT_BAR = "#60a5fa";
const EMPTY_BAR = "#5A6070";

function ReceivablesTooltip({
  active,
  payload,
  overdueRolledIntoCurrent,
  hideValues,
}: {
  active?: boolean;
  payload?: { value: number; payload: ChartRow }[];
  overdueRolledIntoCurrent: number;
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
      <p className="text-sm font-semibold text-primary">
        {displayCurrency(row.amount, hideValues)}
      </p>
      <p className="text-xs text-muted-foreground mt-0.5">
        {row.count} parcela{row.count !== 1 ? "s" : ""}
      </p>
      {row.isCurrent && overdueRolledIntoCurrent > 0 && (
        <p className="text-xs text-destructive mt-1">
          Inclui {displayCurrency(overdueRolledIntoCurrent, hideValues)} em atraso
        </p>
      )}
    </div>
  );
}

function barColor(row: ChartRow): string {
  if (row.amount === 0) return EMPTY_BAR;
  return row.isCurrent ? CURRENT_BAR : PRIMARY_BAR;
}

export function ReceivablesProjectionChart({ data }: Props) {
  const { hideValues } = useHideValues();

  if (data === undefined) {
    return (
      <div className="space-y-4">
        <Skeleton className="h-5 w-40" />
        <Skeleton className="h-[240px] w-full rounded-lg" />
      </div>
    );
  }

  const chartData: ChartRow[] = data.history.map((row) => ({
    name: row.label,
    amount: row.amount,
    count: row.count,
    isCurrent: row.isCurrent,
  }));

  const hasReceivables = chartData.some((row) => row.count > 0);

  return (
    <div className="space-y-4">
      <div className="flex flex-col sm:flex-row sm:items-end sm:justify-between gap-1">
        <div>
          <h3 className="font-medium">A receber</h3>
          <p className="text-sm text-muted-foreground">
            Projeção por vencimento — mês atual e próximos meses
          </p>
        </div>
        <p className="text-lg font-semibold text-primary">
          {displayCurrency(data.totalInPeriod, hideValues)}
          <span className="text-xs font-normal text-muted-foreground ml-1.5">no período</span>
        </p>
      </div>

      {!hasReceivables ? (
        <div className="flex h-[200px] items-center justify-center rounded-lg border border-dashed border-border text-sm text-muted-foreground">
          Nenhuma parcela a receber neste período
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
                content={
                  <ReceivablesTooltip
                    overdueRolledIntoCurrent={data.overdueRolledIntoCurrent}
                    hideValues={hideValues}
                  />
                }
                cursor={{ fill: "rgba(255,255,255,0.04)" }}
              />
              <Bar dataKey="amount" radius={[4, 4, 0, 0]} maxBarSize={36}>
                {chartData.map((row) => (
                  <Cell key={row.name} fill={barColor(row)} />
                ))}
              </Bar>
            </BarChart>
          </ResponsiveContainer>
        </div>
      )}
    </div>
  );
}
