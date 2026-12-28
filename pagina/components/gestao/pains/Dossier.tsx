"use client";

// Ato 1: as dores em lista e o dossiê de cada uma (gatilho, remendo, sangria).
import { ArrowUp, Bandage, Droplets, Flame, Zap, type LucideIcon } from "lucide-react";
import { motion } from "motion/react";
import { useState } from "react";
import { Btn, Card } from "@/components/imobgrowth/app/ui";
import { list, str, type Obj } from "@/lib/gestao/mapping";
import { cn } from "@/lib/utils";
import { Act, AddButton } from "../market/parts";
import { newPain } from "./Command";
import { PAIN, type OnEdit } from "./model";

const STEPS: { key: string; name: string; hint: string; icon: LucideIcon; color: string }[] = [
  { key: "moment", name: "Gatilho", hint: "Quando acontece", icon: Zap, color: "#F59E0B" },
  { key: "today", name: "Remendo", hint: "Como resolve hoje", icon: Bandage, color: "#38BDF8" },
  { key: "loss", name: "Sangria", hint: "O que se perde", icon: Droplets, color: "#EF4444" },
];

export function Dossier({ painMap, onEdit, onReorder }: { painMap: Obj; onEdit: OnEdit; onReorder: (pains: Obj[]) => Promise<boolean> }) {
  const pains = list(painMap.pains);
  const [selected, setSelected] = useState(0);
  const [moving, setMoving] = useState(false);
  const index = Math.max(0, Math.min(selected, pains.length - 1));
  const pain = pains[index];

  const add = () => { setSelected(pains.length); onEdit(newPain(painMap)); };
  const change = () => onEdit({
    title: "Editar dor", fields: PAIN, value: pain,
    save: (v) => ({ pain_map: { ...painMap, pains: pains.map((p, i) => (i === index ? v : p)) } }),
    remove: () => ({ pain_map: { ...painMap, pains: pains.filter((_, i) => i !== index) } }),
  });
  const promote = async () => {
    setMoving(true);
    if (await onReorder([pain, ...pains.filter((_, i) => i !== index)])) setSelected(0);
    setMoving(false);
  };

  return (
    <Act id="dores" step={1} title="As dores" question="O que dá errado, quando e o que isso custa?"
      action={<AddButton label="Dor" onClick={add} />}>
      {!pain ? (
        <Card className="p-8 text-center text-sm text-muted-foreground">Nenhuma dor mapeada ainda.</Card>
      ) : (
        <div className="grid gap-3 lg:grid-cols-[minmax(0,19rem)_1fr] lg:items-start">
          <ol className="space-y-2">
            {pains.map((p, i) => (
              <li key={i}>
                <motion.button type="button" onClick={() => setSelected(i)} aria-pressed={i === index}
                  initial={{ opacity: 0, x: -12 }} whileInView={{ opacity: 1, x: 0 }} viewport={{ once: true }} transition={{ delay: i * 0.06 }}
                  className={cn("flex w-full cursor-pointer items-start gap-3 rounded-xl border p-3 text-left transition",
                    i === index ? "border-red-500/60 bg-red-500/10" : "border-border bg-card hover:border-red-500/30")}>
                  <span className={cn("text-2xl font-black leading-none tabular-nums", i === index ? "text-red-500" : "text-muted-foreground/50")}>
                    {String(i + 1).padStart(2, "0")}
                  </span>
                  <span className="min-w-0">
                    {i === 0 && (
                      <span className="mb-0.5 flex items-center gap-1 text-[10px] font-black uppercase tracking-wider text-red-500">
                        <Flame className="size-3" /> Atacar primeiro
                      </span>
                    )}
                    <span className="block text-sm font-bold leading-snug">{str(p.title) || "Sem nome"}</span>
                  </span>
                </motion.button>
              </li>
            ))}
          </ol>

          <motion.div key={index} initial={{ opacity: 0, y: 8 }} animate={{ opacity: 1, y: 0 }}>
            <Card className="space-y-5 p-5 md:p-6">
              <div className="flex flex-wrap items-start justify-between gap-3">
                <h3 className="max-w-xl text-2xl font-black leading-tight tracking-tight text-balance">{str(pain.title) || "Sem nome"}</h3>
                <div className="flex gap-2">
                  {index > 0 && (
                    <Btn variant="ghost" loading={moving} onClick={() => void promote()}><ArrowUp className="size-4" /> Tornar principal</Btn>
                  )}
                  <Btn variant="ghost" onClick={change}>Editar</Btn>
                </div>
              </div>
              <ol className="relative space-y-3">
                <span aria-hidden className="absolute top-5 bottom-5 left-[1.1rem] w-px bg-linear-to-b from-amber-500 via-sky-400 to-red-500" />
                {STEPS.map((s) => (
                  <li key={s.key} className="relative flex gap-4">
                    <span className="z-[1] flex size-9 shrink-0 items-center justify-center rounded-full border-2 bg-card" style={{ borderColor: s.color, color: s.color }}>
                      <s.icon className="size-4" />
                    </span>
                    <div className="min-w-0 flex-1 rounded-xl p-4" style={{ backgroundColor: `${s.color}12` }}>
                      <p className="text-[11px] font-black uppercase tracking-[0.2em]" style={{ color: s.color }}>
                        {s.name} <span className="font-semibold normal-case tracking-normal text-muted-foreground">· {s.hint}</span>
                      </p>
                      <p className="mt-1 whitespace-pre-wrap break-words text-sm leading-relaxed">{str(pain[s.key]) || "Nada preenchido."}</p>
                    </div>
                  </li>
                ))}
              </ol>
              {!!(str(pain.frequency) || str(pain.evidence)) && (
                <div className="space-y-1 text-xs text-muted-foreground">
                  {str(pain.frequency) && <p><span className="font-bold">Frequência:</span> {str(pain.frequency)}</p>}
                  {str(pain.evidence) && <p className="whitespace-pre-wrap break-words"><span className="font-bold">Evidência:</span> {str(pain.evidence)}</p>}
                </div>
              )}
            </Card>
          </motion.div>
        </div>
      )}
    </Act>
  );
}
