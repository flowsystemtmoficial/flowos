"use client";

// Herói: em que fase a operação está, quanto falta para os 40% e o medidor da margem de hoje.
import { motion } from "motion/react";
import { Crosshair } from "lucide-react";
import { money } from "@/lib/gestao/tenants";
import type { BuMetrics } from "@/lib/gestao/types";
import { cn } from "@/lib/utils";
import { Card } from "@/components/imobgrowth/app/ui";
import { clientsForMargin, MIN, neededMrr, percent, phaseOf, PHASES } from "./model";
import type { Unit } from "../costs/model";

export function Hero({ k, unit, fixed }: { k: BuMetrics["kpis"]; unit: Unit | null; fixed: number | null }) {
  const phase = phaseOf(k.mrr, k.margemMensal, k.margemPct);
  const achieved = phase === 2;
  const gap = Math.max(0, neededMrr(k.custoMensal) - k.mrr);
  const need = unit && fixed != null ? clientsForMargin(fixed, unit) : null;
  const missing = need == null ? null : need - k.clientesAtivos;

  // Sempre há um número para perseguir: clientes, quando dá para projetar; senão, o MRR que falta.
  const [big, title, detail] =
    achieved ? [percent(k.margemPct!), "de margem: zona segura", "Agora é proteger a margem e escalar."]
    : missing != null && missing > 0 ? [
        String(missing), `${missing === 1 ? "cliente" : "clientes"} até a margem de ${MIN}%`,
        `No plano ${unit!.planName}: ${need} pagantes no total, você tem ${k.clientesAtivos}.`,
      ]
    : gap >= 0.005 ? [
        money(gap), `de MRR até a margem de ${MIN}%`,
        unit && fixed != null && need == null
          ? `No plano ${unit.planName}, o custo por cliente não deixa chegar lá: revise preço ou custo.`
          : `Com o custo de hoje, o MRR precisa chegar a ${money(neededMrr(k.custoMensal))}.`,
      ]
    : ["1º", "cliente é a próxima conquista", "Sem receita ainda: a margem começa a contar na primeira venda."];

  const instruments = [
    ["MRR", money(k.mrr), undefined],
    ["Queima / mês", money(k.custoMensal), undefined],
    ["Resultado / mês", money(k.margemMensal), k.margemMensal < 0 ? "#EF4444" : "#22C55E"],
    ["Pagantes", String(k.clientesAtivos), undefined],
  ] as const;

  return (
    <Card className="relative overflow-hidden border-primary/40 bg-gradient-to-br from-primary/20 via-card to-card p-0">
      <div aria-hidden className="pointer-events-none absolute -right-24 -top-24 size-96 rounded-full blur-3xl" style={{ background: `${PHASES[phase].color}26` }} />
      <div className="relative space-y-6 p-5 md:p-7">
        <ol className="grid grid-cols-3 gap-2" aria-label="Fase da operação">
          {PHASES.map((p, i) => (
            <li key={p.label} aria-current={i === phase ? "step" : undefined} className={cn(i > phase && "opacity-40")}>
              <div className="h-1.5 overflow-hidden rounded-full bg-muted">
                {i <= phase && (
                  <motion.div className="h-full" style={{ background: PHASES[phase].color }} initial={{ width: 0 }} animate={{ width: "100%" }} transition={{ delay: i * 0.15 }} />
                )}
              </div>
              <div className="mt-2 text-xs font-bold uppercase tracking-[0.15em]" style={i === phase ? { color: p.color } : undefined}>{p.label}</div>
              <div className="hidden text-xs text-muted-foreground sm:block">{p.hint}</div>
            </li>
          ))}
        </ol>

        <div className="grid items-center gap-6 lg:grid-cols-[minmax(0,1fr)_17rem]">
          <div className="space-y-2">
            <span className="flex items-center gap-2 text-xs font-bold uppercase tracking-[0.2em] text-primary">
              <Crosshair aria-hidden className="size-4" /> Próximo objetivo
            </span>
            <motion.div key={big} initial={{ opacity: 0, y: 20 }} animate={{ opacity: 1, y: 0 }}
              className="text-6xl font-black leading-none tabular-nums tracking-tighter md:text-8xl">
              {big}
            </motion.div>
            <p className="text-xl font-black leading-tight md:text-2xl">{title}</p>
            <p className="text-sm text-muted-foreground">{detail}</p>
          </div>
          <Gauge pct={k.margemPct} color={PHASES[phase].color} />
        </div>
      </div>

      <dl className="relative grid grid-cols-2 gap-px border-t border-border bg-border md:grid-cols-4">
        {instruments.map(([label, value, color]) => (
          <div key={label} className="bg-card px-5 py-3">
            <dt className="text-xs text-muted-foreground">{label}</dt>
            <dd className="text-xl font-black tabular-nums" style={{ color }}>{value}</dd>
          </div>
        ))}
      </dl>
    </Card>
  );
}

/** Arco de 0 a 100% de margem, com a marca do mínimo. */
function Gauge({ pct, color }: { pct: number | null; color: string }) {
  const arc = "M 20 100 A 80 80 0 0 1 180 100";
  const angle = Math.PI * (1 - MIN / 100);
  const at = (r: number) => [100 + r * Math.cos(angle), 100 - r * Math.sin(angle)];
  const [x1, y1] = at(68);
  const [x2, y2] = at(92);
  const [tx, ty] = at(101);
  const value = Math.min(100, Math.max(0, pct ?? 0));

  return (
    <svg viewBox="0 -8 200 128" className="mx-auto w-full max-w-68" role="img"
      aria-label={pct == null ? `Margem atual: sem receita ainda. Mínimo de ${MIN}%.` : `Margem atual de ${percent(pct)}. Mínimo de ${MIN}%.`}>
      <path d={arc} fill="none" stroke="var(--muted)" strokeWidth="14" strokeLinecap="round" strokeDasharray={pct == null ? "2 12" : undefined} />
      {value > 0 && (
        <motion.path d={arc} fill="none" stroke={color} strokeWidth="14" strokeLinecap="round"
          initial={{ pathLength: 0 }} animate={{ pathLength: value / 100 }} transition={{ duration: 0.9, ease: "easeOut" }} />
      )}
      <line x1={x1} y1={y1} x2={x2} y2={y2} stroke="currentColor" strokeWidth="2.5" />
      <text x={tx} y={ty} textAnchor="middle" fontSize="9" fill="var(--muted-foreground)">{MIN}%</text>
      <text x="100" y="92" textAnchor="middle" fontSize={pct == null ? 14 : 26} fontWeight="900" fill="currentColor">
        {pct == null ? "sem receita" : percent(pct)}
      </text>
      <text x="100" y="112" textAnchor="middle" fontSize="10" fill="var(--muted-foreground)">
        {pct == null ? "ainda" : "margem de hoje"}
      </text>
    </svg>
  );
}
