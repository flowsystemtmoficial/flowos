"use client";

// Herói da tela: placar das frentes e a jogada mais urgente.
import { ArrowRight, Swords, Zap } from "lucide-react";
import { motion } from "motion/react";
import { money } from "@/lib/gestao/tenants";
import { Btn, Card } from "@/components/imobgrowth/app/ui";
import { STATES, toInput, type Front, type Move } from "./model";

export function Command({ fronts, hours, cost, people, move, onMove }: {
  fronts: Front[]; hours: number; cost: number; people: number; move: Move; onMove: () => void;
}) {
  const covered = fronts.filter((f) => f.people.length > 0).length;
  const stats = [
    { label: "No time", value: String(people) },
    { label: "Horas por semana", value: hours ? `${toInput(hours)}h` : "—" },
    { label: "Custo por mês", value: money(cost) },
  ];

  return (
    <div className="grid gap-4 lg:grid-cols-[minmax(0,1fr)_22rem]">
      <Card className="relative overflow-hidden border-primary/40 bg-gradient-to-br from-primary/20 via-card to-card p-5 md:p-7">
        <div aria-hidden className="pointer-events-none absolute -right-24 -top-24 size-80 rounded-full bg-primary/20 blur-3xl" />
        <div className="relative space-y-5">
          <span className="flex items-center gap-2 text-xs font-bold uppercase tracking-[0.2em] text-primary">
            <Swords className="size-4" /> Frentes cobertas
          </span>
          <motion.div key={covered} initial={{ opacity: 0, y: 16 }} animate={{ opacity: 1, y: 0 }}
            className="text-7xl font-black leading-none tabular-nums tracking-tighter md:text-8xl">
            {covered}<span className="text-3xl text-muted-foreground md:text-4xl">/{fronts.length}</span>
          </motion.div>
          <div className="flex gap-1.5">
            {fronts.map((f, i) => (
              <div key={f.key} className="flex-1 space-y-1">
                <motion.div className="h-2.5 origin-left rounded-full" style={{ backgroundColor: STATES[f.state].color }}
                  initial={{ scaleX: 0 }} animate={{ scaleX: 1 }} transition={{ delay: i * 0.1 }} />
                <span className="block truncate text-[0.65rem] font-semibold text-muted-foreground">{f.label}</span>
              </div>
            ))}
          </div>
          <dl className="flex flex-wrap gap-x-8 gap-y-3">
            {stats.map((s) => (
              <div key={s.label}>
                <dt className="text-xs text-muted-foreground">{s.label}</dt>
                <dd className="text-xl font-bold tabular-nums">{s.value}</dd>
              </div>
            ))}
          </dl>
        </div>
      </Card>

      <Card className="flex flex-col justify-center gap-3 border-amber-500/40 bg-gradient-to-b from-amber-500/10 to-card p-5">
        <span className="flex items-center gap-2 text-xs font-bold uppercase tracking-[0.2em] text-amber-500">
          <Zap className="size-4" /> Próxima jogada
        </span>
        <p className="text-2xl font-black leading-tight tracking-tight">{move.title}</p>
        <p className="text-sm text-muted-foreground">{move.detail}</p>
        {move.cta && <Btn className="self-start" onClick={onMove}>{move.cta} <ArrowRight className="size-4" /></Btn>}
      </Card>
    </div>
  );
}
