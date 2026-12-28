"use client";

// Ato 5: as 19 perguntas em quatro frentes.
import { Check, Flame } from "lucide-react";
import { motion } from "motion/react";
import type { ReactNode } from "react";
import { OFFER_TEST } from "@/lib/gestao/prompts/positioning";
import { cn } from "@/lib/utils";
import { Card } from "@/components/imobgrowth/app/ui";
import { Act, Kicker } from "../market/parts";
import { FRONTS, verdict } from "./model";

export function Proof({ checks, notes, busy, ai, onToggle }: {
  checks: Record<string, unknown>; notes: Record<string, unknown>; busy: boolean; ai: ReactNode; onToggle: (question: string, checked: boolean) => void;
}) {
  const fronts = FRONTS.map((f) => {
    const questions = OFFER_TEST.slice(f.from, f.to);
    const done = questions.filter((q) => checks[q] === true).length;
    return { ...f, questions, done, ratio: done / questions.length };
  });
  const total = fronts.reduce((sum, f) => sum + f.done, 0);
  const weakest = total < OFFER_TEST.length ? fronts.reduce((a, b) => (b.ratio < a.ratio ? b : a)) : null;
  const { text, tone } = verdict(total);

  return (
    <Act id="prova" step={5} title="Prova de fogo" question="Esta oferta aguenta o mercado?" action={<div className="flex flex-wrap gap-2">{ai}</div>}>
      <Card className="flex flex-wrap items-center justify-between gap-3 p-5">
        <div>
          <Kicker>Veredito</Kicker>
          <p className={cn("text-2xl font-black tracking-tight md:text-3xl", tone)}>{text}</p>
        </div>
        <p className="text-4xl font-black tabular-nums">{total}<span className="text-lg text-muted-foreground">/{OFFER_TEST.length}</span></p>
      </Card>
      <div className="grid gap-3 md:grid-cols-2 xl:grid-cols-4">
        {fronts.map((f) => (
          <Card key={f.name} className={cn("space-y-3", f.name === weakest?.name && "border-red-500/50")}>
            <div>
              <div className="flex items-center justify-between gap-2">
                <h3 className="font-black">{f.name}</h3>
                <span className="text-xs font-bold tabular-nums text-muted-foreground">{f.done}/{f.questions.length}</span>
              </div>
              <div className="mt-2 h-1.5 overflow-hidden rounded-full bg-muted">
                <motion.div className={cn("h-full rounded-full", f.ratio === 1 ? "bg-emerald-500" : "bg-primary")}
                  initial={false} animate={{ width: `${f.ratio * 100}%` }} />
              </div>
              {f.name === weakest?.name && (
                <p className="mt-2 flex items-center gap-1 text-[11px] font-bold text-red-500"><Flame className="size-3" /> Frente mais fraca</p>
              )}
            </div>
            {f.questions.map((q) => {
              const on = checks[q] === true;
              return (
                <label key={q} className={cn("flex cursor-pointer items-start gap-2 rounded-lg border p-2 text-xs transition has-focus-visible:ring-2 has-focus-visible:ring-primary",
                  on ? "border-primary/50 bg-primary/10 font-semibold" : "border-border text-muted-foreground hover:border-primary/50")}>
                  <input type="checkbox" className="sr-only" disabled={busy} checked={on} onChange={(e) => onToggle(q, e.target.checked)} />
                  <span aria-hidden className={cn("mt-px grid size-4 shrink-0 place-items-center rounded border", on ? "border-primary bg-primary text-primary-foreground" : "border-border")}>
                    {on && <Check className="size-3" />}
                  </span>
                  <span>
                    {q}
                    {!on && typeof notes[q] === "string" && <span className="mt-1 block text-[11px] leading-snug opacity-70">{notes[q]}</span>}
                  </span>
                </label>
              );
            })}
          </Card>
        ))}
      </div>
    </Act>
  );
}
