"use client";

// Receita × custo total por quantidade de clientes, com o ponto em que se cruzam.
import { useState } from "react";
import { money } from "@/lib/gestao/tenants";
import { Card } from "@/components/imobgrowth/app/ui";
import { breakEven, scenario, type Unit } from "./model";

const MAX = 100;
const W = 400;
const H = 180;

export function Simulator({ fixed, unit, paying }: { fixed: number; unit: Unit; paying: number | null }) {
  const [clients, setClients] = useState(() => Math.min(MAX, Math.max(10, paying ?? 0)));
  const need = breakEven(fixed, unit);
  const now = scenario(clients, fixed, unit);
  // O gráfico acompanha o controle, sem achatar quando há poucos clientes.
  const span = Math.min(MAX, Math.max(10, Math.ceil(clients * 1.25), need == null ? 0 : Math.ceil(need * 2)));
  const end = scenario(span, fixed, unit);
  const top = Math.max(end.revenue, end.cost, 1);
  const x = (n: number) => (n / span) * W;
  const y = (v: number) => H - (v / top) * (H - 8);
  // Onde as retas se cruzam, sem arredondar para cliente inteiro.
  const cross = need == null ? span : Math.min(span, fixed / (unit.price - unit.variable));
  const at = scenario(cross, fixed, unit);
  const good = now.profit >= 0;

  const readings = [
    ["Receita", money(now.revenue), undefined],
    ["Custo total", money(now.cost), undefined],
    [good ? "Lucro" : "Prejuízo", money(Math.abs(now.profit)), good ? "#34D399" : "#F87171"],
    ["Margem", now.margin == null ? "—" : `${now.margin.toFixed(0)}%`, good ? "#34D399" : "#F87171"],
  ] as const;

  return (
    <Card className="space-y-4 p-5">
      <div className="flex flex-wrap items-baseline justify-between gap-2">
        <div>
          <h2 className="text-lg font-black">Simulador de escala</h2>
          <p className="text-xs text-muted-foreground">Projeção por mês: custo fixo + custo por cliente.</p>
        </div>
        <span className="text-2xl font-black tabular-nums text-primary">{clients} {clients === 1 ? "cliente" : "clientes"}</span>
      </div>

      <svg viewBox={`0 0 ${W} ${H}`} className="w-full overflow-visible" role="img"
        aria-label={`Com ${clients} clientes: receita ${money(now.revenue)}, custo ${money(now.cost)}`}>
        {/* Entre as retas: vermelho antes do cruzamento, verde depois. */}
        <polygon points={`${x(0)},${y(0)} ${x(0)},${y(fixed)} ${x(cross)},${y(at.cost)} ${x(cross)},${y(at.revenue)}`} fill="#EF4444" fillOpacity="0.18" />
        {need != null && cross < span && (
          <polygon points={`${x(cross)},${y(at.revenue)} ${x(span)},${y(end.revenue)} ${x(span)},${y(end.cost)}`} fill="#10B981" fillOpacity="0.22" />
        )}
        <line x1="0" y1={H} x2={W} y2={H} stroke="currentColor" strokeOpacity="0.15" />
        <line x1={x(0)} y1={y(fixed)} x2={x(span)} y2={y(end.cost)} stroke="#F87171" strokeWidth="2.5" />
        <line x1={x(0)} y1={y(0)} x2={x(span)} y2={y(end.revenue)} stroke="#38BDF8" strokeWidth="2.5" />
        <line x1={x(clients)} y1="0" x2={x(clients)} y2={H} stroke="currentColor" strokeOpacity="0.4" strokeDasharray="3 3" />
        <circle cx={x(clients)} cy={y(now.revenue)} r="4" fill="#38BDF8" />
        <circle cx={x(clients)} cy={y(now.cost)} r="4" fill="#F87171" />
        {need != null && cross <= span && <circle cx={x(cross)} cy={y(at.revenue)} r="6" fill="#FBBF24" />}
      </svg>

      <div className="flex flex-wrap gap-4 text-xs text-muted-foreground">
        <span className="flex items-center gap-1.5"><span className="size-2 rounded-full bg-sky-400" /> Receita</span>
        <span className="flex items-center gap-1.5"><span className="size-2 rounded-full bg-red-400" /> Custo total</span>
        {need != null && <span className="flex items-center gap-1.5"><span className="size-2 rounded-full bg-amber-400" /> Equilíbrio: {need}</span>}
      </div>

      <input type="range" min={1} max={MAX} value={clients} onChange={(e) => setClients(Number(e.target.value))}
        className="w-full cursor-pointer accent-primary" aria-label="Quantidade de clientes" />

      <div className="grid grid-cols-2 gap-3 sm:grid-cols-4">
        {readings.map(([label, value, color]) => (
          <div key={label} className="rounded-xl bg-muted/50 p-3">
            <div className="text-xs text-muted-foreground">{label}</div>
            <div className="text-lg font-black tabular-nums" style={{ color }}>{value}</div>
          </div>
        ))}
      </div>
    </Card>
  );
}
