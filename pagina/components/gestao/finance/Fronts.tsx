"use client";

// As quatro frentes do Financeiro, cada uma com um número vivo, e a trajetória MRR × custo.
import { ArrowUpRight, Boxes, PiggyBank, Receipt, Tag } from "lucide-react";
import Link from "next/link";
import { Area, AreaChart, CartesianGrid, ResponsiveContainer, Tooltip, XAxis, YAxis } from "recharts";
import { money } from "@/lib/gestao/tenants";
import type { BuMetrics } from "@/lib/gestao/types";
import { Card } from "@/components/imobgrowth/app/ui";
import { contribution, type Unit } from "../costs/model";
import type { Overview } from "../investments/model";
import { month } from "../overview/rules";

export function Fronts({ fixed, unit, summary }: { fixed: number | null; unit: Unit | null; summary: Overview["summary"] }) {
  const critical = summary?.itensCriticos;
  const fronts = [
    {
      href: "/gestao/financeiro", name: "Custos", icon: Receipt,
      value: fixed == null ? "—" : money(fixed * 12), hint: "queima em 12 meses",
    },
    {
      href: "/gestao/financeiro/investimentos", name: "Investimentos", icon: PiggyBank,
      value: summary ? money(Number(summary.totalInvestido ?? 0)) : "—", hint: "capital em campo",
    },
    {
      href: "/gestao/financeiro/estoque", name: "Estoque", icon: Boxes,
      value: critical == null ? "—" : String(critical), hint: critical === 1 ? "item crítico" : "itens críticos",
      alert: !!critical,
    },
    {
      href: "/gestao/precificacao", name: "Precificação", icon: Tag,
      value: unit ? money(unit.price) : "—", hint: unit ? `sobra ${money(contribution(unit))} por cliente` : "mensalidade do plano",
    },
  ];

  return (
    <nav aria-label="Frentes do financeiro" className="grid grid-cols-2 gap-3 lg:grid-cols-4">
      {fronts.map(({ href, name, icon: Icon, value, hint, alert }) => (
        <Link key={href} href={href} className="group rounded-2xl border border-border bg-card p-4 transition hover:-translate-y-0.5 hover:border-primary">
          <div className="flex items-center justify-between text-muted-foreground">
            <span className="flex items-center gap-2 text-xs font-bold uppercase tracking-[0.15em]"><Icon aria-hidden className="size-4" /> {name}</span>
            <ArrowUpRight aria-hidden className="size-4 group-hover:text-primary" />
          </div>
          <div className={alert ? "mt-2 text-2xl font-black tabular-nums text-amber-500" : "mt-2 text-2xl font-black tabular-nums"}>{value}</div>
          <div className="text-xs text-muted-foreground">{hint}</div>
        </Link>
      ))}
    </nav>
  );
}

export function History({ points }: { points: NonNullable<BuMetrics["historico"]> }) {
  const data = points.map((p) => ({ mes: month(p.mes), MRR: p.mrr, Custo: p.custo }));
  const tick = { fontSize: 11, fill: "var(--muted-foreground)" };

  return (
    <Card className="space-y-3 p-5">
      <div className="flex flex-wrap items-center justify-between gap-2">
        <h2 className="text-lg font-black">Trajetória</h2>
        <div className="flex gap-4 text-xs text-muted-foreground">
          <span className="flex items-center gap-1.5"><span className="size-2 rounded-full bg-primary" /> MRR</span>
          <span className="flex items-center gap-1.5"><span className="size-2 rounded-full bg-red-400" /> Custo</span>
        </div>
      </div>
      <div className="h-52" role="img" aria-label="MRR e custo mensal ao longo dos meses">
        <ResponsiveContainer width="100%" height="100%">
          <AreaChart data={data} margin={{ top: 8, right: 8, left: 0, bottom: 0 }}>
            <CartesianGrid vertical={false} stroke="var(--border)" />
            <XAxis dataKey="mes" tickLine={false} axisLine={false} tick={tick} />
            <YAxis width={56} tickLine={false} axisLine={false} tick={tick} tickFormatter={(v: number) => v.toLocaleString("pt-BR", { notation: "compact" })} />
            <Tooltip formatter={(v) => money(Number(v))} contentStyle={{ background: "var(--card)", border: "1px solid var(--border)", borderRadius: 8, fontSize: 12 }} />
            <Area type="monotone" dataKey="MRR" stroke="var(--primary)" strokeWidth={3} fill="var(--primary)" fillOpacity={0.18} />
            <Area type="monotone" dataKey="Custo" stroke="#F87171" strokeWidth={2} fill="#F87171" fillOpacity={0.08} />
          </AreaChart>
        </ResponsiveContainer>
      </div>
    </Card>
  );
}
