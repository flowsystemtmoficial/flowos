"use client";

// Mapa de campanha: os marcos até os 40% (e o retorno do capital) com o simulador "e se eu tiver N clientes?".
import { motion } from "motion/react";
import { Check, Flag, PiggyBank, Scale, Trophy } from "lucide-react";
import { useState, type ReactNode } from "react";
import { money } from "@/lib/gestao/tenants";
import { cn } from "@/lib/utils";
import { Btn, Card } from "@/components/imobgrowth/app/ui";
import { scenario, type Unit } from "../costs/model";
import { Chips } from "../parts";
import { clientsLabel, MIN, milestonesOf, percent, type Milestone } from "./model";

const ICONS = { first: Flag, even: Scale, margin: Trophy, capital: PiggyBank };
const MAX = 500;

export function Campaign({ unit, missing, fixed, capital, paying, plans, planId, onPlan }: {
  unit: Unit | null; missing: ReactNode; fixed: number | null; capital: number; paying: number;
  plans: Record<string, string>; planId: string; onPlan: (id: string) => void;
}) {
  // null = segue os clientes reais até o usuário mexer no controle.
  const [picked, setPicked] = useState<number | null>(null);
  const clients = picked ?? paying;
  const marks = unit && fixed != null ? milestonesOf(fixed, capital, unit) : [];
  const max = Math.min(MAX, Math.max(10, paying, Math.ceil(Math.max(0, ...marks.map((m) => m.clients ?? 0)) * 1.25)));

  return (
    <Card className="space-y-5 p-5 md:p-6">
      <div className="flex flex-wrap items-center justify-between gap-2">
        <div>
          <h2 className="text-lg font-black">Mapa de campanha</h2>
          <p className="text-xs text-muted-foreground">Cada marco com os clientes e o MRR que ele pede.</p>
        </div>
        {Object.keys(plans).length > 1 && <Chips options={plans} value={planId} onChange={onPlan} />}
      </div>

      {!unit || fixed == null ? (
        <div className="rounded-xl border border-dashed border-border p-5 text-sm text-muted-foreground">
          {fixed == null ? "Carregando os custos…" : missing}
        </div>
      ) : (
        <>
          <ol className={cn("grid gap-3 sm:grid-cols-2", marks.length === 4 ? "lg:grid-cols-4" : "lg:grid-cols-3")}>
            {marks.map((m, i) => <Mark key={m.id} mark={m} step={i + 1} unit={unit} paying={paying} clients={clients} />)}
          </ol>
          <Simulation clients={clients} max={max} fixed={fixed} unit={unit} onChange={setPicked} />
          {picked != null && picked !== paying && (
            <Btn variant="ghost" onClick={() => setPicked(null)}>Voltar para hoje ({clientsLabel(paying)})</Btn>
          )}
        </>
      )}
    </Card>
  );
}

function Mark({ mark, step, unit, paying, clients }: { mark: Milestone; step: number; unit: Unit; paying: number; clients: number }) {
  const Icon = ICONS[mark.id];
  const need = mark.clients;
  const done = need != null && paying >= need;
  const lit = need != null && clients >= need;
  const progress = need == null ? 0 : Math.min(100, (clients / need) * 100);

  return (
    <motion.li initial={{ opacity: 0, y: 12 }} animate={{ opacity: 1, y: 0 }} transition={{ delay: step * 0.08 }}
      className={cn(
        "relative flex flex-col gap-3 rounded-xl border p-4 transition-colors",
        lit ? "border-emerald-500/60 bg-emerald-500/10 shadow-lg shadow-emerald-500/10" : "border-border bg-muted/30",
      )}>
      <div className="flex items-center justify-between">
        <span className={cn("flex size-9 items-center justify-center rounded-full", lit ? "bg-emerald-500 text-white" : "bg-muted text-muted-foreground")}>
          {done ? <Check aria-hidden className="size-5" /> : <Icon aria-hidden className="size-4" />}
        </span>
        <span className="text-xs font-bold uppercase tracking-[0.15em] text-muted-foreground">
          {done ? "Conquistado" : lit ? "Na simulação" : `Marco ${step}`}
        </span>
      </div>
      <div>
        <h3 className="font-bold">{mark.title}</h3>
        <p className="text-xs text-muted-foreground">{mark.hint}</p>
      </div>
      <div className="mt-auto">
        {need == null ? (
          <p className="text-sm font-semibold text-red-500">Fora de alcance neste plano.</p>
        ) : (
          <>
            <div className="text-3xl font-black tabular-nums">{need}</div>
            <div className="text-xs text-muted-foreground">{need === 1 ? "cliente" : "clientes"} · MRR {money(need * unit.price)}</div>
          </>
        )}
      </div>
      <div className="h-1.5 overflow-hidden rounded-full bg-muted">
        <div className={cn("h-full transition-all", lit ? "bg-emerald-500" : "bg-primary")} style={{ width: `${progress}%` }} />
      </div>
    </motion.li>
  );
}

function Simulation({ clients, max, fixed, unit, onChange }: {
  clients: number; max: number; fixed: number; unit: Unit; onChange: (n: number) => void;
}) {
  const now = scenario(clients, fixed, unit);
  const color = now.margin != null && now.margin >= MIN ? "#22C55E" : now.profit >= 0 && clients > 0 ? "#F59E0B" : "#EF4444";
  const readings = [
    ["Receita / mês", money(now.revenue), undefined],
    ["Custo total / mês", money(now.cost), undefined],
    ["Resultado / mês", money(now.profit), color],
    ["Margem projetada", now.margin == null ? "—" : percent(now.margin), color],
  ] as const;

  return (
    <div className="space-y-3 rounded-xl border border-border bg-background/40 p-4">
      <div className="flex flex-wrap items-baseline justify-between gap-2">
        <span className="text-sm font-bold">E se eu tiver…</span>
        <span className="text-2xl font-black tabular-nums text-primary">{clientsLabel(clients)}</span>
      </div>
      <input type="range" min={0} max={max} value={clients} onChange={(e) => onChange(Number(e.target.value))}
        className="w-full cursor-pointer accent-primary" aria-label="Quantidade de clientes simulada" />
      <dl className="grid grid-cols-2 gap-3 sm:grid-cols-4">
        {readings.map(([label, value, tone]) => (
          <div key={label}>
            <dt className="text-xs text-muted-foreground">{label}</dt>
            <dd className="text-lg font-black tabular-nums" style={{ color: tone }}>{value}</dd>
          </div>
        ))}
      </dl>
    </div>
  );
}
