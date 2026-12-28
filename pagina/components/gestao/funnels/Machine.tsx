"use client";

// A máquina: os funis nas três fases da jornada, cada um com a sua silhueta.
import { ChevronRight, Plus } from "lucide-react";
import Link from "next/link";
import { Fragment } from "react";
import {
  bottleneck, countdown, daysToD, PHASES, phaseOf, realSales, saleIndex, STATUS, STATUS_COLOR, strategyColor, STRATEGIES, targets,
  type Funnel, type Phase,
} from "@/lib/gestao/funnel";
import { money } from "@/lib/gestao/tenants";
import { Pill } from "@/components/imobgrowth/app/ui";
import { Kicker } from "../market/parts";
import { FunnelShape } from "./Shape";

export function Machine({ funnels, visible, onCreate }: { funnels: Funnel[]; visible: Funnel[]; onCreate: (strategy: string) => void }) {
  return (
    <div className="grid gap-3 lg:grid-cols-[minmax(0,1fr)_auto_minmax(0,1fr)_auto_minmax(0,1fr)]">
      {(Object.keys(PHASES) as Phase[]).map((phase, i) => {
        const { nome, pergunta, seed } = PHASES[phase];
        const list = visible.filter((f) => phaseOf(f) === phase);
        const empty = !funnels.some((f) => phaseOf(f) === phase);
        return (
          <Fragment key={phase}>
            {i > 0 && <ChevronRight aria-hidden className="size-6 rotate-90 justify-self-center text-primary lg:mt-6 lg:rotate-0" />}
            <section aria-label={nome} className="space-y-3">
              <header className="border-b-2 border-primary/40 pb-2">
                <Kicker className="text-primary">Fase {i + 1}</Kicker>
                <div className="flex flex-wrap items-baseline justify-between gap-2">
                  <h2 className="text-xl font-black tracking-tight">{nome}</h2>
                  <span className="text-sm font-bold tabular-nums">{money(list.reduce((a, f) => a + f.vendas * f.ticket, 0))}</span>
                </div>
                <p className="text-xs text-muted-foreground">{pergunta}</p>
              </header>
              {list.map((f) => <FunnelCard key={f.id} f={f} next={funnels.find((o) => o.id === f.proximoId)?.nome} />)}
              {empty ? (
                <button type="button" onClick={() => onCreate(seed)}
                  className="flex w-full cursor-pointer flex-col items-center gap-2 rounded-2xl border border-dashed border-border p-6 text-center text-sm text-muted-foreground hover:border-primary hover:text-foreground">
                  <Plus className="size-5" />
                  <span>Fase sem funil: a máquina vaza aqui.</span>
                  <b>Criar {STRATEGIES[seed].nome}</b>
                </button>
              ) : !list.length && <p className="p-4 text-center text-xs text-muted-foreground">Nenhum funil com esse filtro.</p>}
            </section>
          </Fragment>
        );
      })}
    </div>
  );
}

function FunnelCard({ f, next }: { f: Funnel; next?: string }) {
  const goals = targets(f);
  const worst = bottleneck(f);
  const sale = saleIndex(f);
  const color = strategyColor(f);
  const days = daysToD(f);
  const todo = f.etapas.flatMap((e) => e.checklist);
  return (
    <Link href={`/gestao/funil-de-vendas/${f.id}`}
      className="block space-y-3 rounded-2xl border border-border bg-card p-4 transition hover:-translate-y-0.5 hover:border-primary hover:shadow-lg"
      style={{ borderTopColor: color, borderTopWidth: 3 }}>
      <div className="flex items-start justify-between gap-2">
        <div className="min-w-0">
          <p className="text-[11px] font-black uppercase tracking-wider" style={{ color }}>{STRATEGIES[f.estrategia]?.nome ?? "Personalizada"}</p>
          <h3 className="font-bold leading-snug">{f.nome}</h3>
        </div>
        <Pill color={STATUS_COLOR[f.status]}>{STATUS[f.status]}</Pill>
      </div>
      <FunnelShape color={color} bands={f.etapas.map((e, i) => ({
        key: e.id || String(i), label: e.nome, value: goals[i] != null ? `${Math.round(goals[i]!)} ${e.medida}` : undefined,
        sale: i === sale, bad: i === worst,
      }))} />
      <div className="flex flex-wrap justify-between gap-x-3 text-xs text-muted-foreground">
        <span><b className="text-foreground">{Math.round(realSales(f))}/{Math.round(f.vendas)}</b> vendas</span>
        {todo.length > 0 && <span>{todo.filter((c) => c.ok).length}/{todo.length} tarefas</span>}
        <span>{days == null ? "Sem Dia D" : countdown(days)}</span>
      </div>
      {worst != null && <p className="text-xs font-bold text-red-500">Gargalo em {f.etapas[worst].nome}</p>}
      {next && <p className="truncate text-xs text-muted-foreground">→ alimenta {next}</p>}
    </Link>
  );
}
