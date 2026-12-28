"use client";

import { ChevronRight, FileText } from "lucide-react";
import { Btn, Card } from "@/components/imobgrowth/app/ui";
import { list, str } from "@/lib/gestao/mapping";
import {
  AMBER, byPriority, readiness, readinessColor, score, verdict, type Play,
} from "@/lib/gestao/product-insights";
import type { Product } from "@/lib/gestao/prompts/product-map";

const SHOWN = 5;
const RADIUS = 52;
const CIRCUMFERENCE = 2 * Math.PI * RADIUS;

/** Veredito do produto: anel de prontidão, frase, pitch da ficha e os números. */
export function Hero({ product, onSheet }: { product: Product; onSheet: () => void }) {
  const ready = readiness(product);
  const color = readinessColor(ready);
  const essentials = byPriority(product, "essencial");
  const extras = byPriority(product, "diferencial");
  const gaps = list(product.lacunas).filter((g) => g.impacto === "alto").length;
  const pitch = [["Para quem", str(product.para_quem)], ["Dor que resolve", str(product.problema)]].filter(([, v]) => v);

  return (
    <Card className="relative overflow-hidden p-5 md:p-8">
      <div aria-hidden className="pointer-events-none absolute -top-32 -left-20 size-96 rounded-full opacity-25 blur-3xl" style={{ backgroundColor: color }} />
      <div aria-hidden className="pointer-events-none absolute -right-24 -bottom-32 size-96 rounded-full bg-primary/20 blur-3xl" />
      <div aria-hidden className="pointer-events-none absolute inset-x-0 top-0 h-1" style={{ backgroundColor: color }} />

      <div className="relative flex flex-col items-center gap-6 md:flex-row md:gap-10">
        <div className="relative size-40 shrink-0 md:size-48" role="img" aria-label={`Prontidão para vender: ${ready === null ? "sem dados" : `${ready}%`}`}>
          <svg viewBox="0 0 120 120" className="size-full -rotate-90">
            <circle cx="60" cy="60" r={RADIUS} fill="none" strokeWidth="9" className="stroke-muted" />
            <circle cx="60" cy="60" r={RADIUS} fill="none" strokeWidth="9" strokeLinecap="round" stroke={color}
              strokeDasharray={CIRCUMFERENCE} strokeDashoffset={CIRCUMFERENCE * (1 - (ready ?? 0) / 100)}
              className="transition-[stroke-dashoffset] duration-1000 motion-reduce:transition-none" />
          </svg>
          <div className="absolute inset-0 flex flex-col items-center justify-center">
            <span className="text-4xl font-black tabular-nums md:text-5xl" style={{ color }}>{ready === null ? "—" : `${ready}%`}</span>
            <span className="text-[10px] font-bold tracking-widest text-muted-foreground uppercase">prontidão</span>
          </div>
        </div>

        <div className="min-w-0 flex-1 text-center md:text-left">
          <p className="text-xs font-bold tracking-[0.25em] text-primary uppercase">{str(product.categoria) || "Produto"}</p>
          <p className="mt-2 text-2xl font-black tracking-tight text-balance md:text-4xl">{verdict(product)}</p>
          {pitch.length > 0 && (
            <dl className="mt-4 space-y-1 text-left text-sm">
              {pitch.map(([label, value]) => (
                <div key={label}>
                  <dt className="inline font-semibold">{label}: </dt>
                  <dd className="inline text-muted-foreground" title={value}>{value.length > 160 ? `${value.slice(0, 160)}…` : value}</dd>
                </div>
              ))}
            </dl>
          )}
          <Btn variant="ghost" className="mt-4" onClick={onSheet}><FileText className="size-4" />Abrir ficha</Btn>
        </div>
      </div>

      <dl className="relative mt-6 grid grid-cols-2 gap-4 border-t border-border pt-5 sm:grid-cols-4">
        <Stat label="Essenciais prontos" value={`${essentials.filter((f) => f.situacao === "sim").length} de ${essentials.length}`} />
        <Stat label="Diferenciais" value={score(extras) === null ? "—" : `${score(extras)}%`} />
        <Stat label="Concorrentes" value={list(product.mercado).length} />
        <Stat label="Brechas de alto impacto" value={gaps} color={gaps ? AMBER : undefined} />
      </dl>
    </Card>
  );
}

function Stat({ label, value, color }: { label: string; value: string | number; color?: string }) {
  return (
    <div className="border-l-2 border-primary/40 pl-3">
      <dt className="text-xs text-muted-foreground">{label}</dt>
      <dd className="text-2xl font-black tabular-nums" style={color ? { color } : undefined}>{value}</dd>
    </div>
  );
}

export function Plays({ plays, onPlay }: { plays: Play[]; onPlay: (play: Play) => void }) {
  return (
    <Card className="overflow-hidden p-0">
      <div className="flex flex-wrap items-baseline justify-between gap-2 px-4 pt-4">
        <h2 className="text-lg font-bold tracking-tight">Próximas jogadas</h2>
        <p className="text-xs text-muted-foreground">{plays.length} {plays.length === 1 ? "pendente" : "pendentes"}</p>
      </div>
      {plays.length === 0 ? (
        <p className="px-4 py-5 text-sm text-muted-foreground">Nada urgente. Bom momento para vender.</p>
      ) : (
        <ol className="mt-3 divide-y divide-border border-t border-border">
          {plays.slice(0, SHOWN).map((play, i) => (
            <li key={play.key}>
              <button type="button" onClick={() => onPlay(play)} className="flex w-full cursor-pointer items-center gap-3 px-4 py-3 text-left hover:bg-muted/50">
                <span className="flex size-8 shrink-0 items-center justify-center rounded-full text-sm font-black"
                  style={{ color: play.color, backgroundColor: `${play.color}22` }}>
                  {i + 1}
                </span>
                <span className="min-w-0 flex-1">
                  <span className="block text-sm font-semibold">{play.title}</span>
                  <span className="block truncate text-xs text-muted-foreground">{play.detail}</span>
                </span>
                <ChevronRight className="size-4 shrink-0 text-muted-foreground" />
              </button>
            </li>
          ))}
        </ol>
      )}
    </Card>
  );
}
