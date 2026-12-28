"use client";

// Onde o dinheiro vaza: a jornada do cliente, com a etapa prioritária marcada.
import { Flame } from "lucide-react";
import { motion } from "motion/react";
import { useState } from "react";
import { Btn, Card, Pill } from "@/components/imobgrowth/app/ui";
import { STAGES, list, str, texts, type Obj } from "@/lib/gestao/mapping";
import { cn } from "@/lib/utils";
import { editStage, hottest, type OnEdit } from "./model";
import { Act, Kicker } from "./parts";

const HEAT: Record<string, { label: string; color: string; height: string }> = {
  alta: { label: "Alta", color: "#EF4444", height: "md:h-32" },
  media: { label: "Média", color: "#F59E0B", height: "md:h-24" },
  baixa: { label: "Baixa", color: "#38BDF8", height: "md:h-20" },
};
const COLD = { label: "Sem nota", color: "#94A3B8", height: "md:h-16" };

export function Journey({ map, onEdit, step = 3 }: { map: Obj; onEdit: OnEdit; step?: number }) {
  const journey = list(map.jornada);
  const hot = hottest(journey);
  const [picked, setPicked] = useState<number | null>(null);
  const index = picked ?? Math.max(0, hot);
  const stage = journey[index] ?? {};
  const title = `${index + 1}. ${STAGES[index][1]}`;
  const plays = texts(stage.ia_entra);
  const touches = texts(stage.pontos_de_contato);
  return (
    <Act id="jornada" step={step} title="Onde o dinheiro vaza" question="Em qual etapa do cliente a IA muda o jogo?">
      <ol className="grid gap-2 md:grid-cols-5 md:items-end">
        {STAGES.map(([key, name], i) => {
          const heat = HEAT[str(journey[i]?.intensidade_ia)] ?? COLD;
          return (
            <li key={key}>
              {i === hot && (
                <p className="mb-1 flex items-center justify-center gap-1 text-xs font-black uppercase tracking-wider text-red-500">
                  <Flame className="size-3.5" /> Atacar aqui
                </p>
              )}
              <motion.button type="button" onClick={() => setPicked(i)} aria-pressed={i === index}
                initial={{ opacity: 0, y: 16 }} whileInView={{ opacity: 1, y: 0 }} viewport={{ once: true }} transition={{ delay: i * 0.08 }}
                className={cn("flex w-full cursor-pointer flex-row items-center justify-between gap-2 rounded-xl border-2 p-3 text-left md:flex-col md:items-start md:justify-end", heat.height)}
                style={{ borderColor: i === index ? heat.color : `${heat.color}40`, backgroundColor: `${heat.color}${i === index ? "26" : "0F"}` }}>
                <span className="text-base font-black">{i + 1}. {name}</span>
                <span className="text-xs font-semibold" style={{ color: heat.color }}>IA: {heat.label}</span>
              </motion.button>
            </li>
          );
        })}
      </ol>

      <motion.div key={index} initial={{ opacity: 0, y: 8 }} animate={{ opacity: 1, y: 0 }}>
        <Card className="space-y-5 p-5 md:p-6">
          <div className="flex flex-wrap items-center justify-between gap-2">
            <div className="flex flex-wrap items-center gap-2">
              <h3 className="text-xl font-black">{title}</h3>
              {str(stage.kpi) && <Pill color="#10B981">Métrica: {str(stage.kpi)}</Pill>}
            </div>
            <Btn variant="ghost" onClick={() => onEdit(editStage(map, index, title))}>Editar</Btn>
          </div>
          <div className="grid gap-3 md:grid-cols-2">
            <div className="rounded-xl bg-muted/50 p-4">
              <Kicker>Como funciona hoje</Kicker>
              <p className="mt-1 whitespace-pre-wrap text-sm">{str(stage.hoje) || "Nada preenchido."}</p>
            </div>
            <div className="rounded-xl border border-red-500/30 bg-red-500/5 p-4">
              <Kicker className="text-red-500">Onde perde dinheiro ou tempo</Kicker>
              <p className="mt-1 whitespace-pre-wrap text-sm">{str(stage.perda) || "Nada preenchido."}</p>
            </div>
          </div>
          {!!plays.length && (
            <div className="space-y-2">
              <Kicker className="text-primary">Jogadas de IA</Kicker>
              <ol className="grid gap-2 md:grid-cols-2">
                {plays.map((p, i) => (
                  <li key={i} className="flex items-start gap-3 rounded-xl border border-primary/30 bg-primary/5 p-3 text-sm">
                    <span className="flex size-6 shrink-0 items-center justify-center rounded-full bg-primary text-xs font-black text-primary-foreground">{i + 1}</span>
                    <span>{p}</span>
                  </li>
                ))}
              </ol>
            </div>
          )}
          {!!touches.length && (
            <div className="flex flex-wrap items-center gap-2">
              <Kicker>Pontos de contato</Kicker>
              {touches.map((t, i) => <Pill key={i}>{t}</Pill>)}
            </div>
          )}
        </Card>
      </motion.div>
    </Act>
  );
}
