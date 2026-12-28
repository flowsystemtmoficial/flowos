"use client";

// Placar da máquina: receita real contra a meta e a próxima jogada.
import { ArrowRight, TriangleAlert, Zap } from "lucide-react";
import { motion } from "motion/react";
import Link from "next/link";
import { nextMove, realSales, type Funnel } from "@/lib/gestao/funnel";
import { money } from "@/lib/gestao/tenants";
import { cn } from "@/lib/utils";
import { Btn, Card } from "@/components/imobgrowth/app/ui";
import { Kicker } from "../market/parts";

export function Hero({ funnels, visible, onCreate }: { funnels: Funnel[]; visible: Funnel[]; onCreate: () => void }) {
  const sum = (v: (f: Funnel) => number) => visible.reduce((a, f) => a + v(f), 0);
  const real = sum((f) => realSales(f) * f.ticket);
  const goal = sum((f) => f.vendas * f.ticket);
  const spent = sum((f) => f.investimentoReal);
  const percent = goal > 0 ? Math.round((real / goal) * 100) : 0;
  const move = nextMove(funnels);
  const stats = [
    ["Vendas (real / meta)", `${Math.round(sum(realSales))} / ${Math.round(sum((f) => f.vendas))}`],
    ["Investido", money(spent)],
    ["ROAS", spent > 0 ? `${(real / spent).toFixed(1).replace(".", ",")}x` : "—"],
    ["Funis rodando", `${funnels.filter((f) => f.status === "rodando").length} de ${funnels.length}`],
  ];

  return (
    <Card className="relative overflow-hidden p-0">
      <div aria-hidden className="pointer-events-none absolute inset-0 bg-[radial-gradient(70%_90%_at_15%_0%,color-mix(in_srgb,var(--primary)_28%,transparent),transparent_70%)]" />
      <div aria-hidden className="pointer-events-none absolute inset-x-0 top-0 h-1 bg-primary" />
      <div className="relative flex flex-col items-center gap-6 p-6 md:flex-row md:gap-10 md:p-8">
        <div className="relative grid size-40 shrink-0 place-items-center">
          <svg aria-hidden viewBox="0 0 100 100" className="absolute inset-0 -rotate-90 text-primary">
            <circle cx="50" cy="50" r="45" fill="none" stroke="currentColor" strokeWidth="7" className="opacity-15" />
            {percent > 0 && (
              <motion.circle cx="50" cy="50" r="45" fill="none" stroke="currentColor" strokeWidth="7" strokeLinecap="round"
                initial={{ pathLength: 0 }} animate={{ pathLength: Math.min(1, percent / 100) }} transition={{ duration: 1 }} />
            )}
          </svg>
          <div className="text-center">
            <div className="text-3xl font-black tabular-nums">{percent}%</div>
            <Kicker>da meta</Kicker>
          </div>
        </div>
        <div className="w-full space-y-4 text-center md:text-left">
          <div>
            <Kicker className="text-primary">Receita da máquina</Kicker>
            <p className="text-4xl font-black tracking-tight tabular-nums md:text-5xl">{money(real)}</p>
            <p className="text-sm text-muted-foreground">de {money(goal)} que os funis podem trazer neste ciclo</p>
          </div>
          <dl className="grid grid-cols-2 gap-3 sm:grid-cols-4">
            {stats.map(([label, value]) => (
              <div key={label} className="rounded-xl border border-border bg-background/50 p-3">
                <dt className="text-[11px] text-muted-foreground">{label}</dt>
                <dd className="text-lg font-bold tabular-nums">{value}</dd>
              </div>
            ))}
          </dl>
        </div>
      </div>
      <div className={cn("relative flex flex-wrap items-center gap-4 border-t border-border px-6 py-4 md:px-8", move.alerta ? "bg-red-500/10" : "bg-primary/10")}>
        {move.alerta ? <TriangleAlert aria-hidden className="size-6 shrink-0 text-red-500" /> : <Zap aria-hidden className="size-6 shrink-0 text-primary" />}
        <div className="min-w-0 flex-1 basis-60">
          <Kicker>Próxima jogada</Kicker>
          <p className="font-bold">{move.titulo}</p>
          <p className="text-sm text-muted-foreground">{move.detalhe}</p>
        </div>
        {move.id
          ? <Link href={`/gestao/funil-de-vendas/${move.id}`} className="inline-flex items-center gap-2 rounded-lg bg-primary px-3.5 py-2 text-sm font-semibold text-primary-foreground hover:opacity-90">{move.botao} <ArrowRight className="size-4" /></Link>
          : <Btn onClick={onCreate}>{move.botao}</Btn>}
      </div>
    </Card>
  );
}
