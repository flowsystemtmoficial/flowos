import {
  Bar,
  BarChart,
  Legend,
  ResponsiveContainer,
  Tooltip,
  XAxis,
  YAxis,
} from "recharts";
import { Skeleton } from "@/components/ui/skeleton";
import { displayCurrency } from "@/lib/hideValues";
import { useHideValues } from "@/hooks/use-hide-values";

export type CashFlowData = {
  history: Array<{
    month: string;
    label: string;
    inflows: number;
    outflows: number;
    net: number;
    isCurrent: boolean;
  }>;
  totalInflows: number;
  totalOutflows: number;
  totalNet: number;
};

type Props = {
  data: CashFlowData | undefined;
};

type ChartRow = {
  name: string;
  inflows: number;
  outflows: number;
  isCurrent: boolean;
};

function CashFlowTooltip({
  active,
  payload,
  hideValues,
}: {
  active?: boolean;
  payload?: { dataKey: string; value: number; payload: ChartRow }[];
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
      <p className="text-xs text-success">
        Entradas: {displayCurrency(row.inflows, hideValues)}
      </p>
      <p className="text-xs text-destructive">
        Saídas: {displayCurrency(row.outflows, hideValues)}
      </p>
      <p className="text-sm font-semibold mt-1">
        Líquido: {displayCurrency(row.inflows - row.outflows, hideValues)}
      </p>
    </div>
  );
}

export function CashFlowChart({ data }: Props) {
  const { hideValues } = useHideValues();

  if (data === undefined) {
    return (
      <div className="space-y-4">
        <Skeleton className="h-5 w-40" />
        <Skeleton className="h-[280px] w-full rounded-lg" />
      </div>
    );
  }

  const chartData: ChartRow[] = data.history.map((row) => ({
    name: row.label,
    inflows: row.inflows,
    outflows: row.outflows,
    isCurrent: row.isCurrent,
  }));

  const hasData = chartData.some((row) => row.inflows > 0 || row.outflows > 0);

  return (
    <div className="space-y-4">
      <div className="flex flex-col sm:flex-row sm:items-end sm:justify-between gap-1">
        <div>
          <h3 className="font-medium">Fluxo de caixa mensal</h3>
          <p className="text-sm text-muted-foreground">
            Entradas (pagamentos) vs saídas (custos de veículos)
          </p>
        </div>
        <p className="text-lg font-semibold">
          {displayCurrency(data.totalNet, hideValues)}
          <span className="text-xs font-normal text-muted-foreground ml-1.5">líquido no período</span>
        </p>
      </div>

      {!hasData ? (
        <div className="flex h-[200px] items-center justify-center rounded-lg border border-dashed border-border text-sm text-muted-foreground">
          Nenhuma movimentação no período
        </div>
      ) : (
        <div className="h-[280px] w-full min-h-[280px]">
          <ResponsiveContainer width="100%" height={280}>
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
              <Tooltip content={<CashFlowTooltip hideValues={hideValues} />} />
              <Legend />
              <Bar dataKey="inflows" name="Entradas" fill="#22c55e" radius={[4, 4, 0, 0]} maxBarSize={28} />
              <Bar dataKey="outflows" name="Saídas" fill="#ef4444" radius={[4, 4, 0, 0]} maxBarSize={28} />
            </BarChart>
          </ResponsiveContainer>
        </div>
      )}
    </div>
  );
}
