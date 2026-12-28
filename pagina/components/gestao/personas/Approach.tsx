"use client";

// Ato 4: quando atacar (radar de gatilhos), onde encontrar e como falar.
import { Ban, Check } from "lucide-react";
import { motion } from "motion/react";
import { useState } from "react";
import type { Obj } from "@/lib/gestao/mapping";
import { cn } from "@/lib/utils";
import { Card } from "@/components/imobgrowth/app/ui";
import { Act, EditButton, Kicker } from "../market/parts";
import { care, lines, type Edit } from "./model";
import { Blank, Reveal } from "./parts";

export function Approach({ persona, onEdit }: { persona: Obj; onEdit: Edit }) {
  const [active, setActive] = useState<number | null>(null);
  const triggers = lines(persona.triggers), channels = lines(persona.channels);
  const { always, never } = care(persona.communication_care);

  return (
    <Act id="abordagem" step={4} title="Como chegar" question="Quando atacar, onde encontrar e como falar?"
      action={<EditButton label="Editar abordagem" onClick={() => onEdit(["triggers", "channels", "communication_care"])} />}>
      {triggers.length ? (
        <Card className="grid items-center gap-5 p-5 md:grid-cols-[18rem_1fr]">
          <Radar count={triggers.length} active={active} onPick={setActive} />
          <div>
            <Kicker>Quando atacar</Kicker>
            <ol className="mt-2 space-y-1">
              {triggers.map((t, i) => (
                <li key={i} onMouseEnter={() => setActive(i)} onMouseLeave={() => setActive(null)}
                  className={cn("flex gap-3 rounded-lg px-2 py-1.5 text-sm", active === i && "bg-primary/10")}>
                  <span className="font-black tabular-nums text-primary">{i + 1}</span>
                  <span>{t}</span>
                </li>
              ))}
            </ol>
          </div>
        </Card>
      ) : <Blank field="triggers" onEdit={onEdit} />}

      {channels.length ? (
        <Card className="p-5">
          <Kicker>Onde encontrar, em ordem de prioridade</Kicker>
          <ol className="mt-3 space-y-2">
            {channels.map((c, i) => (
              <li key={i}>
                <Reveal i={i} className="flex items-center gap-3">
                  <span className={cn("grid size-8 shrink-0 place-items-center rounded-full text-sm font-black tabular-nums",
                    i === 0 ? "bg-primary text-primary-foreground" : "bg-muted")}>{i + 1}</span>
                  <div className="min-w-0 flex-1">
                    <p className="text-sm">{c}</p>
                    <div aria-hidden className="mt-1 h-1 rounded-full bg-primary/50" style={{ width: `${100 - (i / channels.length) * 75}%` }} />
                  </div>
                </Reveal>
              </li>
            ))}
          </ol>
        </Card>
      ) : <Blank field="channels" onEdit={onEdit} />}

      {always.length + never.length ? (
        <div className="grid gap-3 md:grid-cols-2">
          <Rules title="Faça" items={always} good />
          <Rules title="Nunca" items={never} />
        </div>
      ) : <Blank field="communication_care" onEdit={onEdit} />}
    </Act>
  );
}

function Rules({ title, items, good }: { title: string; items: string[]; good?: boolean }) {
  const Icon = good ? Check : Ban;
  return (
    <Card className={cn("p-5", good ? "border-emerald-500/40" : "border-red-500/40")}>
      <Kicker className={good ? "text-emerald-500" : "text-red-500"}>{title}</Kicker>
      <ul className="mt-3 space-y-2">
        {items.map((t, i) => (
          <li key={i} className="flex gap-2 text-sm">
            <Icon aria-hidden className={cn("mt-0.5 size-4 shrink-0", good ? "text-emerald-500" : "text-red-500")} />
            <span>{t}</span>
          </li>
        ))}
        {!items.length && <li className="text-sm text-muted-foreground">Nada registrado.</li>}
      </ul>
    </Card>
  );
}

/** Um ponto por gatilho, espalhados em volta do alvo, com a varredura girando. */
function Radar({ count, active, onPick }: { count: number; active: number | null; onPick: (i: number | null) => void }) {
  const point = (i: number) => {
    const angle = (i / count) * Math.PI * 2 - Math.PI / 2;
    const r = [78, 54, 66][i % 3];
    // Arredonda para o servidor e o navegador escreverem o mesmo número.
    return { x: +(100 + Math.cos(angle) * r).toFixed(2), y: +(100 + Math.sin(angle) * r).toFixed(2) };
  };
  return (
    <div className="relative mx-auto aspect-square w-full max-w-72 text-primary">
      <motion.div aria-hidden className="absolute inset-[5%] rounded-full opacity-25"
        style={{ background: "conic-gradient(from 0deg, transparent 270deg, currentColor)" }}
        animate={{ rotate: 360 }} transition={{ duration: 6, repeat: Infinity, ease: "linear" }} />
      <svg aria-hidden viewBox="0 0 200 200" className="relative">
        {[90, 66, 42, 18].map((r) => <circle key={r} cx="100" cy="100" r={r} fill="none" stroke="currentColor" className="opacity-25" />)}
        <path d="M10 100H190M100 10V190" stroke="currentColor" className="opacity-15" />
        {Array.from({ length: count }, (_, i) => {
          const { x, y } = point(i);
          return (
            <g key={i} onMouseEnter={() => onPick(i)} onMouseLeave={() => onPick(null)} className="cursor-pointer">
              <circle cx={x} cy={y} r={active === i ? 13 : 10} fill="currentColor" />
              <text x={x} y={y} textAnchor="middle" dominantBaseline="central" className="fill-primary-foreground text-[10px] font-black">{i + 1}</text>
            </g>
          );
        })}
      </svg>
    </div>
  );
}
