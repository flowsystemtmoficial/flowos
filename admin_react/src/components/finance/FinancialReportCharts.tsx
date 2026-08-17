import type { ReactNode } from "react";
import {
  Bar,
  BarChart,
  Cell,
  Line,
  LineChart,
  ResponsiveContainer,
  Tooltip,
  XAxis,
  YAxis,
} from "recharts";
import { displayCurrency, HIDDEN_CURRENCY_LABEL, TYPE_COLORS } from "@/lib/financialReportDisplay";
import { cn, formatCurrency } from "@/lib/utils";

type ByType = { type: string; label: string; received: number };
type ByMethod = { method: string; label: string; received: number; share: number };
type ByCategory = { categoryId: string; name: string; received: number; share: number };
type HistoryRow = {
  month: string;
  label: string;
  total: number;
  byType: Record<string, number>;
  isCurrent: boolean;
};

type Props = {
  byType: ByType[];
  byMethod: ByMethod[];
  byCategory: ByCategory[];
  history: HistoryRow[];
  hideValues: boolean;
  storeEnabled: boolean;
  eventsEnabled: boolean;
};

function ChartTooltip({
  active,
  payload,
  hideValues,
}: {
  active?: boolean;
  payload?: { value: number; payload: { label?: string; name?: string } }[];
  hideValues: boolean;
}) {
  if (!active || !payload?.length) return null;
  const row = payload[0];
  return (
    <div className="bg-card border border-border p-2.5 rounded-xl shadow-2xl">
      <p className="text-[10px] font-black text-muted-foreground uppercase tracking-wider mb-1">
        {row.payload.label ?? row.payload.name}
      </p>
      <p className="text-sm font-black text-foreground">
        {hideValues ? HIDDEN_CURRENCY_LABEL : formatCurrency(row.value as number)}
      </p>
    </div>
  );
}

export function FinancialReportCharts({
  byType,
  byMethod,
  byCategory,
  history,
  hideValues,
  storeEnabled,
  eventsEnabled,
}: Props) {
  const typeChartData = byType
    .filter((t) => t.received > 0)
    .map((t) => ({ name: t.label, label: t.label, value: t.received, type: t.type }));

  const methodChartData = byMethod.map((m) => ({
    name: m.label,
    label: m.label,
    value: m.received,
    share: m.share,
  }));

  const categoryChartData = byCategory.map((c) => ({
    name: c.name,
    label: c.name,
    value: c.received,
    share: c.share,
  }));

  const historyChartData = history.map((h) => ({
    name: h.label,
    label: h.label,
    value: h.total,
    isCurrent: h.isCurrent,
  }));

  const betaNote =
    !storeEnabled || !eventsEnabled ? (
      <p className="text-[10px] text-muted-foreground mb-3">
        {!eventsEnabled && !storeEnabled
          ? "Eventos e loja desativados no Unidade — valores históricos continuam no relatório."
          : !eventsEnabled
            ? "Eventos desativados — inscrições antigas ainda aparecem aqui."
            : "Loja desativada — pedidos antigos ainda aparecem aqui."}
      </p>
    ) : null;

  return (
    <div className="space-y-4">
      <ChartCard title="Visão geral">
        {betaNote}
        {typeChartData.length === 0 ? (
          <EmptyChart message="Nenhum recebimento neste mês." />
        ) : (
          <div className="h-[240px] w-full">
            <ResponsiveContainer width="100%" height="100%">
              <BarChart data={typeChartData} layout="vertical" margin={{ left: 8, right: 16 }}>
                <XAxis type="number" hide={hideValues} tick={{ fontSize: 9 }} />
                <YAxis
                  type="category"
                  dataKey="name"
                  width={100}
                  tick={{ fill: "#8A919E", fontSize: 10, fontWeight: 700 }}
                />
                <Tooltip content={<ChartTooltip hideValues={hideValues} />} />
                <Bar dataKey="value" radius={[0, 6, 6, 0]}>
                  {typeChartData.map((entry) => (
                    <Cell key={entry.type} fill={TYPE_COLORS[entry.type] ?? "#64748b"} />
                  ))}
                </Bar>
              </BarChart>
            </ResponsiveContainer>
          </div>
        )}
        <div className="flex flex-wrap gap-2 mt-3">
          {byType.map((t) => (
            <span
              key={t.type}
              className="text-[10px] font-bold text-muted-foreground px-2 py-1 rounded-lg bg-muted/30"
            >
              {t.label}: {displayCurrency(t.received, hideValues)}
            </span>
          ))}
        </div>
      </ChartCard>

      <ChartCard title="Evolução">
        <div className="h-[260px] w-full">
          <ResponsiveContainer width="100%" height="100%">
            <LineChart data={historyChartData} margin={{ top: 8, right: 8, left: -16, bottom: 0 }}>
              <XAxis dataKey="name" tick={{ fill: "#5A6070", fontSize: 9, fontWeight: 700 }} />
              <YAxis
                hide={hideValues}
                tick={{ fill: "#5A6070", fontSize: 9 }}
                tickFormatter={(v) => (v >= 1000 ? `R$ ${(v / 1000).toFixed(0)}k` : `R$ ${v}`)}
              />
              <Tooltip content={<ChartTooltip hideValues={hideValues} />} />
              <Line
                type="monotone"
                dataKey="value"
                stroke="#22c55e"
                strokeWidth={2}
                dot={{ r: 3, fill: "#22c55e88" }}
                activeDot={{ r: 5, fill: "#22c55e" }}
              />
            </LineChart>
          </ResponsiveContainer>
        </div>
      </ChartCard>

      <ChartCard title="Pagamento">
        {methodChartData.length === 0 ? (
          <EmptyChart message="Sem pagamentos confirmados." />
        ) : (
          <>
            <div className="h-[220px] w-full">
              <ResponsiveContainer width="100%" height="100%">
                <BarChart
                  data={methodChartData}
                  margin={{ top: 8, right: 8, left: -16, bottom: 0 }}
                >
                  <XAxis dataKey="name" tick={{ fill: "#5A6070", fontSize: 9, fontWeight: 700 }} />
                  <YAxis hide={hideValues} tick={{ fontSize: 9 }} />
                  <Tooltip content={<ChartTooltip hideValues={hideValues} />} />
                  <Bar dataKey="value" fill="#f97316" radius={[6, 6, 0, 0]} />
                </BarChart>
              </ResponsiveContainer>
            </div>
            <ul className="mt-3 space-y-2">
              {byMethod.map((m) => (
                <li
                  key={m.method}
                  className="flex justify-between text-xs font-medium text-muted-foreground"
                >
                  <span>{m.label}</span>
                  <span className="text-card-foreground font-bold">
                    {displayCurrency(m.received, hideValues)}{" "}
                    <span className="text-muted-foreground font-medium">
                      ({hideValues ? "••%" : `${Math.round(m.share)}%`})
                    </span>
                  </span>
                </li>
              ))}
            </ul>
          </>
        )}
      </ChartCard>

      <ChartCard title="Turmas">
        {categoryChartData.length === 0 ? (
          <EmptyChart message="Sem mensalidades/diárias pagas com turma vinculada." />
        ) : (
          <>
            <div className="h-[220px] w-full">
              <ResponsiveContainer width="100%" height="100%">
                <BarChart
                  data={categoryChartData}
                  layout="vertical"
                  margin={{ left: 8, right: 16 }}
                >
                  <XAxis type="number" hide={hideValues} />
                  <YAxis
                    type="category"
                    dataKey="name"
                    width={110}
                    tick={{ fill: "#8A919E", fontSize: 10, fontWeight: 700 }}
                  />
                  <Tooltip content={<ChartTooltip hideValues={hideValues} />} />
                  <Bar dataKey="value" fill="#3b82f6" radius={[0, 6, 6, 0]} />
                </BarChart>
              </ResponsiveContainer>
            </div>
            <ul className="mt-3 space-y-2">
              {byCategory.map((c) => (
                <li
                  key={c.categoryId}
                  className="flex justify-between text-xs font-medium text-muted-foreground"
                >
                  <span className="truncate pr-2">{c.name}</span>
                  <span className="text-card-foreground font-bold shrink-0">
                    {displayCurrency(c.received, hideValues)} (
                    {hideValues ? "••%" : `${Math.round(c.share)}%`})
                  </span>
                </li>
              ))}
            </ul>
          </>
        )}
      </ChartCard>
    </div>
  );
}

function ChartCard({
  title,
  children,
  className,
}: {
  title: string;
  children: ReactNode;
  className?: string;
}) {
  return (
    <div
      className={cn(
        "rounded-2xl border border-card-border p-4 sm:p-5 bg-card shadow-card card-accent-top",
        className,
      )}
    >
      <h3 className="text-xs font-bold uppercase tracking-wider text-muted-foreground mb-4">
        {title}
      </h3>
      {children}
    </div>
  );
}

function EmptyChart({ message }: { message: string }) {
  return (
    <div className="h-[200px] flex items-center justify-center text-xs text-muted-foreground">
      {message}
    </div>
  );
}
