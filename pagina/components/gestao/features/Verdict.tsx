"use client";

import { Play } from "lucide-react";
import { Btn, Card } from "@/components/imobgrowth/app/ui";
import { stats, verdict, type Board, type Get } from "./model";

const RADIUS = 52;
const CIRCUMFERENCE = 2 * Math.PI * RADIUS;

/** Dá para vender hoje? Anel dos essenciais provados, frase e os números. */
export function Verdict({ board, get, onStart }: { board: Board; get: Get; onStart: () => void }) {
  const s = stats(board.items, get);
  const { color, title, detail } = verdict(board, get);
  const numbers: [string, string | number, string?][] = [
    ["Funcionam", s.works, "#10B981"], ["Com problema", s.broken, s.broken ? "#EF4444" : undefined],
    ["Sem teste", s.untested], ["Cobertura total", `${s.coverage}%`],
  ];

  return (
    <Card className="relative overflow-hidden p-5 md:p-8">
      <div aria-hidden className="pointer-events-none absolute -top-32 -left-20 size-96 rounded-full opacity-25 blur-3xl" style={{ backgroundColor: color }} />
      <div aria-hidden className="pointer-events-none absolute -right-24 -bottom-32 size-96 rounded-full bg-primary/20 blur-3xl" />
      <div aria-hidden className="pointer-events-none absolute inset-x-0 top-0 h-1" style={{ backgroundColor: color }} />

      <div className="relative flex flex-col items-center gap-6 md:flex-row md:gap-10">
        <div className="relative size-40 shrink-0 md:size-48" role="img" aria-label={`${s.criticalWorks} de ${s.critical} funções essenciais funcionam`}>
          <svg viewBox="0 0 120 120" className="size-full -rotate-90">
            <circle cx="60" cy="60" r={RADIUS} fill="none" strokeWidth="9" className="stroke-muted" />
            <circle cx="60" cy="60" r={RADIUS} fill="none" strokeWidth="9" strokeLinecap="round" stroke={color}
              strokeDasharray={CIRCUMFERENCE} strokeDashoffset={CIRCUMFERENCE * (1 - s.criticalPercent / 100)}
              className="transition-[stroke-dashoffset] duration-1000 motion-reduce:transition-none" />
          </svg>
          <div className="absolute inset-0 flex flex-col items-center justify-center">
            <span className="text-4xl font-black tabular-nums md:text-5xl" style={{ color }}>{s.criticalWorks}<span className="text-xl text-muted-foreground">/{s.critical}</span></span>
            <span className="text-[10px] font-bold tracking-widest text-muted-foreground uppercase">essenciais</span>
          </div>
        </div>

        <div className="min-w-0 flex-1 text-center md:text-left">
          <p className="text-xs font-bold tracking-[0.25em] text-primary uppercase">Dá para vender hoje?</p>
          <p className="mt-2 text-3xl font-black tracking-tight text-balance md:text-5xl" style={{ color }}>{title}</p>
          <p className="mt-3 max-w-xl text-sm text-muted-foreground">{detail}</p>
          <Btn className="mt-5 px-6 py-3 text-base shadow-lg shadow-primary/30" onClick={onStart}>
            <Play className="size-4" />{s.coverage ? "Continuar prova" : "Iniciar prova"}
          </Btn>
        </div>
      </div>

      <dl className="relative mt-6 grid grid-cols-2 gap-4 border-t border-border pt-5 sm:grid-cols-4">
        {numbers.map(([label, value, tone]) => (
          <div key={label} className="border-l-2 border-primary/40 pl-3">
            <dt className="text-xs text-muted-foreground">{label}</dt>
            <dd className="text-2xl font-black tabular-nums" style={tone ? { color: tone } : undefined}>{value}</dd>
          </div>
        ))}
      </dl>
    </Card>
  );
}
