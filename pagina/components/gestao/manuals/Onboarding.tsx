"use client";

// Implantar: pré-voo, o trilho dos dias e o que vem depois da primeira semana.
import { motion } from "motion/react";
import { Flag, PlaneTakeoff } from "lucide-react";
import { useState, type ReactNode } from "react";
import { Card } from "@/components/imobgrowth/app/ui";
import { cn } from "@/lib/utils";
import { EditButton, Kicker } from "../market/parts";
import { dayOf, sentences, type Line } from "./model";
import { focusRing, itemId, type ToolProps } from "./parts";

export function Onboarding({ lines, focus, onEdit }: ToolProps) {
  const before = lines.filter((l) => dayOf(l).day === "antes");
  const after = lines.filter((l) => dayOf(l).day === "depois");
  const days = [...new Set(lines.map((l) => dayOf(l).day).filter((d): d is number => typeof d === "number"))].sort((a, b) => a - b);
  const focused = lines.find((l) => l.index === focus);
  const focusedDay = focused ? dayOf(focused).day : null;
  const [picked, setPicked] = useState<number>(typeof focusedDay === "number" ? focusedDay : (days[0] ?? 1));
  const day = days.includes(picked) ? picked : days[0];
  const ofDay = lines.filter((l) => dayOf(l).day === day);

  const item = (l: Line, fallback: string) => (
    <div key={l.index} id={itemId(l.index)} className={cn("space-y-2 rounded-xl border border-border p-3", focusRing(focus === l.index))}>
      <div className="flex items-start justify-between gap-2">
        <h3 className="font-bold">{l.title || fallback}</h3>
        <EditButton label="Editar etapa" onClick={() => onEdit(l)} />
      </div>
      <ul className="space-y-1.5">
        {sentences(l.body).map((s, i) => (
          <li key={i} className="flex gap-2 text-sm leading-relaxed text-muted-foreground">
            <span aria-hidden className="mt-2 size-1.5 shrink-0 rounded-full bg-sky-500" />{s}
          </li>
        ))}
      </ul>
    </div>
  );

  const block = (title: string, icon: ReactNode, list: Line[]) => !!list.length && (
    <Card className="space-y-3">
      <Kicker className="flex items-center gap-1.5 text-sky-500">{icon} {title}</Kicker>
      <div className="grid gap-3 lg:grid-cols-2">{list.map((l) => item(l, title))}</div>
    </Card>
  );

  return (
    <div className="space-y-4">
      <p className="text-sm text-muted-foreground">Da assinatura à primeira semana. O andamento de cada cliente é marcado na ficha dele.</p>
      {block("Pré-voo", <PlaneTakeoff className="size-3.5" />, before)}

      {day !== undefined && (
        <Card className="space-y-4 border-sky-500/30 bg-linear-to-br from-sky-500/10 to-card">
          <div role="tablist" aria-label="Dias da implantação" className="flex gap-2 overflow-x-auto pb-1">
            {days.map((d) => {
              const weekday = lines.map(dayOf).find((x) => x.day === d && x.weekday)?.weekday;
              return (
                <button key={d} type="button" role="tab" aria-selected={d === day} onClick={() => setPicked(d)}
                  className={cn("relative min-w-20 flex-1 cursor-pointer rounded-xl border px-3 py-2 text-center",
                    d === day ? "border-sky-500 text-foreground" : "border-border text-muted-foreground hover:bg-muted")}>
                  {d === day && <motion.span layoutId="onboarding-day" className="absolute inset-0 rounded-xl bg-sky-500/20 shadow-[0_0_20px] shadow-sky-500/30" />}
                  <span className="relative block text-[10px] font-bold uppercase tracking-widest">Dia</span>
                  <span className="relative block text-2xl font-black tabular-nums">{d}</span>
                  <span className="relative block truncate text-[10px]">{weekday || " "}</span>
                </button>
              );
            })}
          </div>
          <motion.div key={day} initial={{ opacity: 0, y: 10 }} animate={{ opacity: 1, y: 0 }} className="space-y-3">
            {ofDay.map((l) => item(l, `Dia ${day}`))}
          </motion.div>
        </Card>
      )}

      {block("Depois da semana 1", <Flag className="size-3.5" />, after)}
    </div>
  );
}
