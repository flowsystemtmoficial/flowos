"use client";

// Aba Meu caixa: o que este preço vira com carteira, e a distância até R$ 10 mil/mês.
import { Flag } from "lucide-react";
import { useState } from "react";
import type { Plan } from "@/lib/gestao/plans";
import { isPaying, money, useTenants } from "@/lib/gestao/tenants";
import { Card } from "@/components/imobgrowth/app/ui";
import { Kpi } from "../parts";

const GOAL = 10_000;
const MAX = 150;
const W = 400;
const H = 160;
const MONTHS = Array.from({ length: 13 }, (_, i) => i);

export function Cash({ plan, cost, once }: { plan: Plan | undefined; cost: number; once: number }) {
  const [clients, setClients] = useState(10);
  const tenants = useTenants();
  const paying = tenants.data?.filter(isPaying).length;

  if (!plan) return <Card className="text-sm text-muted-foreground">Crie um plano na aba Oferta.</Card>;
  const { setupPrice: setup, monthlyPrice: pay } = plan;
  const mrr = pay * clients;
  const year1 = setup * clients + mrr * 12;
  const profit = mrr - cost * clients;
  // Mês 0 é a assinatura: entra a implantação e sai o custo único.
  const income = (m: number) => (setup + pay * m) * clients;
  const left = (m: number) => (setup - once + (pay - cost) * m) * clients;
  const top = Math.max(income(12), left(12), 1);
  const bottom = Math.min(0, left(0), left(12));
  const y = (v: number) => H - ((v - bottom) / (top - bottom)) * (H - 8);
  const line = (f: (m: number) => number) => MONTHS.map((m) => `${(m / 12) * W},${y(f(m))}`).join(" ");
  const hasCost = cost > 0 || once > 0;
  const need = pay > 0 ? Math.ceil(GOAL / pay) : null;
  const marks = need ? [10, 50].filter((n) => n < need) : [];

  return (
    <div className="space-y-4">
      {need != null && (
        <Card className="space-y-4 p-5">
          <div className="flex flex-wrap items-end justify-between gap-3">
            <div>
              <h3 className="flex items-center gap-2 text-lg font-black"><Flag className="size-5 text-primary" /> Rumo a {money(GOAL)}/mês</h3>
              <p className="text-sm text-muted-foreground">
                {paying == null ? "Lendo os clientes pagantes…"
                  : paying >= need ? "Meta alcançada neste preço."
                  : `Você tem ${paying} ${paying === 1 ? "cliente pagante" : "clientes pagantes"}. Faltam ${need - paying}.`}
              </p>
            </div>
            <div className="text-right">
              <span className="text-6xl font-black leading-none tabular-nums tracking-tighter text-primary">{need}</span>
              <p className="text-xs text-muted-foreground">clientes neste preço</p>
            </div>
          </div>
          <div className="relative pb-5">
            <div className="h-4 overflow-hidden rounded-full bg-muted" role="progressbar" aria-label="Clientes pagantes em relação à meta"
              aria-valuenow={paying ?? 0} aria-valuemin={0} aria-valuemax={need}>
              <div className="h-full rounded-full bg-emerald-500" style={{ width: `${Math.min(100, ((paying ?? 0) / need) * 100)}%` }} />
            </div>
            {marks.map((n) => (
              <span key={n} className="absolute top-0 flex -translate-x-1/2 flex-col items-center text-[10px] font-bold text-muted-foreground" style={{ left: `${(n / need) * 100}%` }}>
                <span className="h-4 w-px bg-foreground/50" />{n}
              </span>
            ))}
          </div>
        </Card>
      )}

      <Card className="space-y-4 p-5">
        <div className="flex flex-wrap items-baseline justify-between gap-2">
          <h3 className="text-lg font-black">Se você tiver</h3>
          <span className="text-2xl font-black tabular-nums text-primary">{clients} {clients === 1 ? "cliente" : "clientes"}</span>
        </div>
        <input type="range" min={1} max={MAX} className="w-full cursor-pointer accent-primary" aria-label="Quantidade de clientes" value={clients} onChange={(e) => setClients(Number(e.target.value))} />
        <div className="grid gap-3 sm:grid-cols-2 lg:grid-cols-4">
          <Kpi label="Entra de implantação" value={money(setup * clients)} hint="uma vez" />
          <Kpi label="Recorrência" value={`${money(mrr)}/mês`} hint="MRR da carteira" />
          <Kpi label="1º ano" value={money(year1)} hint="implantação + 12 meses" />
          {cost > 0 && <Kpi label="Sobra por mês" value={money(profit)} hint={`MRR − ${money(cost)} por cliente × ${clients}`} color={profit >= 0 ? "#10B981" : "#EF4444"} />}
        </div>

        <div className="space-y-2">
          <div className="text-xs font-bold uppercase text-muted-foreground">Caixa acumulado em 12 meses</div>
          <svg viewBox={`0 0 ${W} ${H}`} className="max-h-64 w-full overflow-visible" role="img"
            aria-label={`Em 12 meses entram ${money(income(12))}${hasCost ? ` e sobram ${money(left(12))}` : ""}`}>
            <line x1="0" y1={y(0)} x2={W} y2={y(0)} stroke="currentColor" strokeOpacity="0.2" />
            <polygon points={`0,${y(0)} ${line(income)} ${W},${y(0)}`} fill="var(--primary)" fillOpacity="0.15" />
            <polyline points={line(income)} fill="none" stroke="var(--primary)" strokeWidth="2.5" />
            {hasCost && <polyline points={line(left)} fill="none" stroke="#10B981" strokeWidth="2.5" />}
          </svg>
          <div className="flex justify-between text-[10px] text-muted-foreground"><span>Assinatura</span><span>Mês 6</span><span>Mês 12</span></div>
          <div className="flex flex-wrap gap-4 text-xs text-muted-foreground">
            <span className="flex items-center gap-1.5"><span className="size-2 rounded-full bg-primary" /> Entrou: <b className="text-foreground">{money(income(12))}</b></span>
            {hasCost && <span className="flex items-center gap-1.5"><span className="size-2 rounded-full bg-emerald-500" /> Sobrou, só com o custo por cliente: <b className="text-foreground">{money(left(12))}</b></span>}
          </div>
        </div>
      </Card>
    </div>
  );
}
