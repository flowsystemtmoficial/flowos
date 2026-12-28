"use client";

import { ChevronRight, MessageCircle } from "lucide-react";
import Link from "next/link";
import { useState } from "react";
import { Card } from "@/components/imobgrowth/app/ui";
import { cn } from "@/lib/utils";
import { AMBER, RED, fleetHealth, healthColor, orgsAtRisk, verdict, type DayErrors, type Overview, type Play } from "./pdv";

const SHOWN = 5;
const RADIUS = 52;
const CIRCUMFERENCE = 2 * Math.PI * RADIUS;

/** Veredito da frota: anel de saúde, frase e os números que sustentam. */
export function PdvHero({ data, live }: { data: Overview; live: boolean }) {
  const score = fleetHealth(data);
  const color = healthColor(score);
  const risk = orgsAtRisk(data);
  return (
    <Card className="relative overflow-hidden p-5 md:p-8">
      <div aria-hidden className="pointer-events-none absolute -top-32 -left-20 size-96 rounded-full opacity-25 blur-3xl" style={{ backgroundColor: color }} />
      <div aria-hidden className="pointer-events-none absolute inset-x-0 top-0 h-1" style={{ backgroundColor: color }} />
      <div className="relative flex flex-col items-center gap-6 md:flex-row md:gap-10">
        <div className="relative size-36 shrink-0 md:size-44" role="img" aria-label={`Saúde da frota: ${score ?? "sem dados"}`}>
          <svg viewBox="0 0 120 120" className="size-full -rotate-90">
            <circle cx="60" cy="60" r={RADIUS} fill="none" strokeWidth="9" className="stroke-muted" />
            <circle cx="60" cy="60" r={RADIUS} fill="none" strokeWidth="9" strokeLinecap="round" stroke={color}
              strokeDasharray={CIRCUMFERENCE} strokeDashoffset={CIRCUMFERENCE * (1 - (score ?? 0) / 100)}
              className="transition-[stroke-dashoffset] duration-1000 motion-reduce:transition-none" />
          </svg>
          <div className="absolute inset-0 flex flex-col items-center justify-center">
            <span className="text-4xl font-black tabular-nums md:text-5xl" style={{ color }}>{score ?? "—"}</span>
            <span className="text-[10px] font-bold tracking-widest text-muted-foreground uppercase">saúde</span>
          </div>
        </div>

        <div className="min-w-0 flex-1 text-center md:text-left">
          <p className="flex items-center justify-center gap-2 text-xs font-bold tracking-widest text-muted-foreground uppercase md:justify-start">
            <span className={cn("size-2 rounded-full", live ? "animate-pulse bg-emerald-500 motion-reduce:animate-none" : "bg-muted-foreground")} />
            {live ? "Atualizado a cada minuto" : "Sem atualização"}
          </p>
          <p className="mt-2 text-2xl font-black tracking-tight text-balance md:text-4xl">{verdict(data)}</p>
          <dl className="mt-5 grid grid-cols-2 gap-4 text-left sm:grid-cols-4">
            <Stat label="Ligados em 24h" value={`${data.devices.online24h} de ${data.devices.total}`} />
            <Stat label="Erros em 24h" value={data.errors.errors24h} color={data.errors.errors24h ? RED : undefined} />
            <Stat label="Avisos em 24h" value={data.errors.warns24h} color={data.errors.warns24h ? AMBER : undefined} />
            <Stat label="Restaurantes em risco" value={risk} color={risk ? RED : undefined} />
          </dl>
        </div>
      </div>
    </Card>
  );
}

function Stat({ label, value, color }: { label: string; value: string | number; color?: string }) {
  return (
    <div className="border-l-2 border-primary/40 pl-3">
      <dt className="text-xs text-muted-foreground">{label}</dt>
      <dd className="text-xl font-bold tabular-nums" style={color ? { color } : undefined}>{value}</dd>
    </div>
  );
}

/** O que fazer agora, do mais urgente para o menos. */
export function PdvPlays({ plays }: { plays: Play[] }) {
  return (
    <Card className="overflow-hidden p-0">
      <div className="flex flex-wrap items-baseline justify-between gap-2 px-4 pt-4">
        <h2 className="text-lg font-bold tracking-tight">Jogadas de agora</h2>
        <p className="text-xs text-muted-foreground">{plays.length} {plays.length === 1 ? "pendente" : "pendentes"}</p>
      </div>
      {plays.length === 0 ? (
        <p className="px-4 py-5 text-sm text-muted-foreground">Nada urgente. Bom momento para instalar o próximo caixa.</p>
      ) : (
        <ol className="mt-3 divide-y divide-border border-t border-border">
          {plays.slice(0, SHOWN).map((play, i) => (
            <li key={play.key} className="flex items-center gap-2 pr-3 hover:bg-muted/50">
              <Link href={play.href} className="flex min-w-0 flex-1 items-center gap-3 py-3 pl-4">
                <span className="flex size-8 shrink-0 items-center justify-center rounded-full text-sm font-black"
                  style={{ color: play.color, backgroundColor: `${play.color}22` }}>
                  {i + 1}
                </span>
                <span className="min-w-0 flex-1">
                  <span className="block text-sm font-semibold">{play.title}</span>
                  <span className="block truncate text-xs text-muted-foreground">{play.detail}</span>
                </span>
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

const dayLabel = (day: string) => `${day.slice(8, 10)}/${day.slice(5, 7)}`;

/** Erros e avisos por dia; passar o mouse ou focar uma barra detalha o dia. */
export function PdvPulse({ days }: { days: DayErrors[] }) {
  const [active, setActive] = useState<string | null>(null);
  const max = Math.max(1, ...days.map((d) => d.error + d.warn));
  const shown = days.find((d) => d.day === active);
  const sum = (key: "error" | "warn") => days.reduce((s, d) => s + d[key], 0);
  return (
    <Card className="flex flex-col">
      <div className="flex flex-wrap items-baseline justify-between gap-2">
        <h2 className="text-lg font-bold tracking-tight">Pulso de 14 dias</h2>
        <p className="text-xs text-muted-foreground" aria-live="polite">
          {shown ? `${dayLabel(shown.day)}: ` : ""}
          <b style={{ color: RED }}>{shown ? shown.error : sum("error")} erros</b> ·{" "}
          <b style={{ color: AMBER }}>{shown ? shown.warn : sum("warn")} avisos</b>
        </p>
      </div>
      <div className="mt-4 flex min-h-36 flex-1 items-stretch gap-1" onMouseLeave={() => setActive(null)}>
        {days.map((d) => (
          <button key={d.day} type="button" aria-label={`${dayLabel(d.day)}: ${d.error} erros, ${d.warn} avisos`}
            onMouseEnter={() => setActive(d.day)} onFocus={() => setActive(d.day)} onBlur={() => setActive(null)}
            className={cn("flex flex-1 cursor-pointer flex-col justify-end overflow-hidden rounded-md bg-muted/40", active === d.day && "bg-muted")}>
            <span className="block w-full" style={{ height: `${(d.error / max) * 100}%`, backgroundColor: RED }} />
            <span className="block w-full" style={{ height: `${(d.warn / max) * 100}%`, backgroundColor: AMBER }} />
          </button>
        ))}
      </div>
      {days.length > 0 && (
        <div className="mt-1 flex justify-between text-[10px] text-muted-foreground">
          <span>{dayLabel(days[0].day)}</span>
          <span>{dayLabel(days[days.length - 1].day)}</span>
        </div>
      )}
      <p className="mt-2 text-xs text-muted-foreground">Dia sem barra pode ser caixa desligado, não caixa saudável.</p>
    </Card>
  );
}
