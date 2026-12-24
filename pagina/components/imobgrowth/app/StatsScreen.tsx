"use client";

import { ArrowDown, ArrowUp } from "lucide-react";
import { useState } from "react";
import { Area, AreaChart, CartesianGrid, Cell, Pie, PieChart, ResponsiveContainer, Tooltip, XAxis, YAxis } from "recharts";
import { useImob, useTenant } from "@/lib/imob-app/queries";
import { cn } from "@/lib/utils";
import { Card, Empty, Page, QueryState, Select } from "./ui";

type Stats = {
  daily: { day: string; views: number }[];
  devices: Record<string, number>;
  conversions: { total: number; form: number; whatsapp: number; previous: number };
  rate: { current: number | null; previous: number | null };
};

const DEVICES = [["mobile", "Celular", "#2563eb"], ["tablet", "Tablet", "#1e3a8a"], ["desktop", "Computador", "#60a5fa"]] as const;
const LINE = "#2563eb";
const tooltipStyle = { background: "var(--card)", border: "1px solid var(--border)", borderRadius: 8, color: "var(--foreground)" };
const percent = (v: number) => `${v.toLocaleString("pt-BR", { maximumFractionDigits: 2 })}%`;

/** Selo "vs período anterior"; some quando não há base de comparação. */
function Change({ current, previous }: { current: number | null; previous: number | null }) {
  if (current === null || !previous) return null;
  const change = ((current - previous) / previous) * 100;
  const up = change >= 0;
  const Icon = up ? ArrowUp : ArrowDown;
  return (
    <span className={cn("inline-flex items-center gap-1 rounded-full px-2 py-0.5 text-xs font-semibold", up ? "bg-green-500/10 text-green-600" : "bg-red-500/10 text-red-500")}>
      <Icon className="size-3" /> {percent(Math.abs(change))} vs período anterior
    </span>
  );
}

function Metric({ label, value, hint, current, previous }: { label: string; value: string; hint: string; current: number | null; previous: number | null }) {
  return (
    <div className="flex flex-col items-center gap-2 rounded-xl border border-border p-4 text-center">
      <p className="text-sm">{label}</p>
      <p className="text-3xl font-bold">{value}</p>
      <Change current={current} previous={previous} />
      <p className="text-xs text-muted-foreground">{hint}</p>
    </div>
  );
}

function Traffic({ devices }: { devices: Stats["devices"] }) {
  const data = DEVICES.map(([key, name, color]) => ({ name, color, value: devices[key] ?? 0 }));
  const total = data.reduce((sum, d) => sum + d.value, 0);
  return (
    <Card className="space-y-3">
      <div>
        <p className="text-sm font-semibold">Tráfego</p>
        <p className="text-xs text-muted-foreground">De onde seus visitantes acessam</p>
      </div>
      {total === 0 ? (
        <p className="py-10 text-center text-sm text-muted-foreground">Nenhum acesso no período.</p>
      ) : (
        <>
          <ResponsiveContainer width="100%" height={180}>
            <PieChart>
              <Pie data={data} dataKey="value" innerRadius={55} outerRadius={80} stroke="var(--card)" strokeWidth={2}>
                {data.map((d) => <Cell key={d.name} fill={d.color} />)}
              </Pie>
              <Tooltip contentStyle={tooltipStyle} itemStyle={{ color: "var(--foreground)" }} />
            </PieChart>
          </ResponsiveContainer>
          {data.map((d) => (
            <div key={d.name} className="flex items-center gap-2 text-sm">
              <span className="size-3 rounded" style={{ background: d.color }} />
              <span className="flex-1">{d.name}</span>
              <span className="text-muted-foreground">{d.value}</span>
              <span className="w-14 text-right font-semibold">{Math.round((d.value / total) * 100)}%</span>
            </div>
          ))}
        </>
      )}
    </Card>
  );
}

/** Um ponto por dia; em 12 meses, um por mês. */
function series(daily: Stats["daily"], byMonth: boolean) {
  const points = new Map<string, number>();
  for (const { day, views } of daily) {
    const [year, month, date] = day.split("-");
    const label = byMonth ? `${month}/${year.slice(2)}` : `${date}/${month}`;
    points.set(label, (points.get(label) ?? 0) + views);
  }
  return [...points].map(([label, views]) => ({ label, views }));
}

export default function StatsScreen() {
  const manager = !!useTenant().data?.isManager;
  const [days, setDays] = useState("30");
  const data = useImob<Stats>("getSiteStats", { days: Number(days) }, { enabled: manager });
  const s = data.data;
  if (!manager) return <Page title="Estatísticas"><Empty>As estatísticas são do gestor da imobiliária.</Empty></Page>;

  return (
    <Page title="Estatísticas" subtitle="Visitas e contatos do seu site" actions={
      <Select value={days} onChange={(e) => setDays(e.target.value)} options={{ "30": "30 dias", "90": "90 dias", "365": "12 meses" }} />
    }>
      <QueryState q={data} />
      {s && (
        <>
          <div className="grid gap-4 lg:grid-cols-3">
            <Traffic devices={s.devices} />
            <Card className="space-y-3 lg:col-span-2">
              <p className="text-sm font-semibold">Conversões</p>
              <div className="grid gap-3 sm:grid-cols-2">
                <Metric
                  label="Total de conversões"
                  value={`${s.conversions.total} ${s.conversions.total === 1 ? "contato" : "contatos"}`}
                  hint={`${s.conversions.form} pelo formulário · ${s.conversions.whatsapp} pelo WhatsApp`}
                  current={s.conversions.total}
                  previous={s.conversions.previous}
                />
                <Metric
                  label="Taxa de conversão do site"
                  value={s.rate.current === null ? "—" : percent(s.rate.current)}
                  hint="Contatos a cada 100 acessos"
                  current={s.rate.current}
                  previous={s.rate.previous}
                />
              </div>
            </Card>
          </div>
          <Card className="space-y-3">
            <p className="text-sm font-semibold">Evolução de acessos</p>
            <ResponsiveContainer width="100%" height={260}>
              <AreaChart data={series(s.daily, days === "365")} margin={{ top: 8, right: 8, left: -16, bottom: 0 }}>
                <defs>
                  <linearGradient id="visits-fill" x1="0" y1="0" x2="0" y2="1">
                    <stop offset="0%" stopColor={LINE} stopOpacity={0.3} />
                    <stop offset="100%" stopColor={LINE} stopOpacity={0} />
                  </linearGradient>
                </defs>
                <CartesianGrid vertical={false} stroke="var(--border)" />
                <XAxis dataKey="label" tickLine={false} axisLine={false} minTickGap={24} tick={{ fontSize: 12, fill: "var(--muted-foreground)" }} />
                <YAxis allowDecimals={false} tickLine={false} axisLine={false} tick={{ fontSize: 12, fill: "var(--muted-foreground)" }} />
                <Tooltip contentStyle={tooltipStyle} />
                <Area type="monotone" dataKey="views" name="Acessos" stroke={LINE} strokeWidth={2} fill="url(#visits-fill)" />
              </AreaChart>
            </ResponsiveContainer>
          </Card>
        </>
      )}
    </Page>
  );
}
