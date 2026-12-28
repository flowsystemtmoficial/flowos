"use client";

import { ChevronRight, MessageCircle } from "lucide-react";
import Link from "next/link";
import { Card } from "@/components/imobgrowth/app/ui";
import { money } from "@/lib/gestao/tenants";
import { cn } from "@/lib/utils";
import type { Restaurant } from "./data";
import { plays, summary } from "./salon";

const SHOWN = 5;

/** Placar do salão: MRR, próximo marco e os números que importam. */
export function Scoreboard({ all }: { all: Restaurant[] }) {
  const s = summary(all);
  const progress = Math.min(100, (s.mrr / s.goal) * 100);
  return (
    <Card className="relative overflow-hidden border-primary/30 bg-linear-to-br from-primary/20 via-card to-card p-5 md:p-7">
      <div aria-hidden className="pointer-events-none absolute -top-24 -right-16 size-72 rounded-full bg-primary/25 blur-3xl" />
      <div className="relative">
        <p className="text-xs font-bold tracking-widest text-primary uppercase">Receita recorrente do salão</p>
        <div className="mt-1 flex flex-wrap items-end justify-between gap-x-4 gap-y-1">
          <p className="text-4xl font-black tracking-tight md:text-6xl">
            {money(s.mrr)}<span className="ml-1 text-base font-semibold text-muted-foreground">/mês</span>
          </p>
          <p className="text-sm text-muted-foreground">
            Faltam <b className="text-foreground">{s.missing} {s.missing === 1 ? "restaurante" : "restaurantes"}</b> para {money(s.goal)}
          </p>
        </div>
        <div className="mt-4 h-3 overflow-hidden rounded-full bg-muted" role="progressbar" aria-label="Progresso até o próximo marco"
          aria-valuemin={0} aria-valuemax={s.goal} aria-valuenow={s.mrr}>
          <div className="h-full rounded-full bg-linear-to-r from-primary/60 to-primary transition-[width] duration-700" style={{ width: `${progress}%` }} />
        </div>
        <dl className="mt-6 grid grid-cols-2 gap-4 lg:grid-cols-4">
          <Stat label="Mesas pagantes" value={`${s.paying} de ${s.total}`} />
          <Stat label="Clientes venderam em 30 dias" value={money(s.revenue)}
            hint={s.revenueChange === null ? undefined : `${s.revenueChange >= 0 ? "▲" : "▼"} ${Math.abs(s.revenueChange)}% sobre os 30 anteriores`}
            hintClass={s.revenueChange !== null && s.revenueChange < 0 ? "text-red-500" : "text-emerald-500"} />
          <Stat label="Ticket médio" value={money(s.ticket)} />
          <Stat label="MRR em risco" value={money(s.atRisk)} valueClass={s.atRisk ? "text-red-500" : "text-emerald-500"}
            hint={s.atRisk ? "frios ou atrasados" : "carteira protegida"} />
        </dl>
      </div>
    </Card>
  );
}

function Stat({ label, value, hint, valueClass, hintClass }: { label: string; value: string; hint?: string; valueClass?: string; hintClass?: string }) {
  return (
    <div className="border-l-2 border-primary/40 pl-3">
      <dt className="text-xs text-muted-foreground">{label}</dt>
      <dd className={cn("text-xl font-bold", valueClass)}>{value}</dd>
      {hint && <dd className={cn("text-xs text-muted-foreground", hintClass)}>{hint}</dd>}
    </div>
  );
}

/** As próximas ações da carteira, da mais urgente para a menos. */
export function SalonPlays({ all }: { all: Restaurant[] }) {
  const list = all
    .flatMap((r) => plays(r).map((play) => ({ r, play })))
    .sort((a, b) => a.play.rank - b.play.rank || b.play.value - a.play.value);
  return (
    <Card className="overflow-hidden p-0">
      <div className="flex flex-wrap items-baseline justify-between gap-2 px-4 pt-4">
        <h2 className="text-lg font-bold tracking-tight">Jogadas do salão</h2>
        <p className="text-xs text-muted-foreground">{list.length} {list.length === 1 ? "pendente" : "pendentes"}</p>
      </div>
      {list.length === 0 ? (
        <p className="px-4 py-5 text-sm text-muted-foreground">Todas as mesas atendidas. Hora de abrir a próxima.</p>
      ) : (
        <ol className="mt-3 divide-y divide-border border-t border-border">
          {list.slice(0, SHOWN).map(({ r, play }, i) => (
            <li key={`${r.slug}-${play.key}`} className="flex items-center gap-2 pr-3 hover:bg-muted/50">
              <Link href={`/gestao/clientes/${r.slug}`} className="flex min-w-0 flex-1 items-center gap-3 py-3 pl-4">
                <span className="flex size-8 shrink-0 items-center justify-center rounded-full text-sm font-black"
                  style={{ color: play.color, backgroundColor: `${play.color}22` }}>
                  {i + 1}
                </span>
                <span className="min-w-0 flex-1">
                  <span className="block text-sm font-semibold">{play.title}</span>
                  <span className="block truncate text-xs text-muted-foreground">{r.nome} · {play.detail}</span>
                </span>
                {play.value > 0 && (
                  <span className="shrink-0 text-right text-xs text-muted-foreground">
                    <b className="block text-sm text-foreground">{money(play.value)}</b>em jogo
                  </span>
                )}
                <ChevronRight className="size-4 shrink-0 text-muted-foreground" />
              </Link>
              {play.whatsapp && (
                <a href={play.whatsapp} target="_blank" rel="noreferrer"
                  className="inline-flex shrink-0 items-center gap-1.5 rounded-lg border border-emerald-500/40 px-2.5 py-1.5 text-xs font-semibold text-emerald-500 hover:bg-emerald-500/10">
                  <MessageCircle className="size-3.5" />
                  <span className="sr-only sm:not-sr-only">WhatsApp</span>
                </a>
              )}
            </li>
          ))}
        </ol>
      )}
    </Card>
  );
}
