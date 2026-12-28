"use client";

// Territórios: os segmentos do mercado como alvos de ataque.
import { Crosshair } from "lucide-react";
import { motion } from "motion/react";
import { useState } from "react";
import { Btn, Card, Pill } from "@/components/imobgrowth/app/ui";
import { list, str, type Obj } from "@/lib/gestao/mapping";
import { cn } from "@/lib/utils";
import { SEGMENT, editItem, type OnEdit } from "./model";
import { Act, AddButton, Kicker } from "./parts";

/** Segmento sem ticket nem canal é o que o mapeamento deixou fora do foco. */
const offFocus = (s: Obj) => !str(s.ticket) && !str(s.canal);

export function Territories({ map, onEdit }: { map: Obj; onEdit: OnEdit }) {
  const segments = list(map.segmentos);
  const [picked, setPicked] = useState(0);
  const index = picked < segments.length ? picked : 0;
  const segment = segments[index];
  return (
    <Act id="territorios" step={2} title="Territórios" question="Quem atacar primeiro, e por onde chegar?"
      action={<AddButton label="Território" onClick={() => onEdit(editItem(map, "segmentos", "Segmentos", SEGMENT))} />}>
      {!segment ? (
        <p className="text-sm text-muted-foreground">Nenhum segmento mapeado.</p>
      ) : (
        <div className="grid gap-3 md:grid-cols-[16rem_1fr] lg:grid-cols-[20rem_1fr]">
          <ol className="space-y-1.5">
            {segments.map((s, i) => (
              <li key={i}>
                <button type="button" onClick={() => setPicked(i)} aria-pressed={i === index}
                  className={cn("flex w-full cursor-pointer items-center gap-3 rounded-xl border p-3 text-left transition",
                    i === index ? "border-primary bg-primary/10" : "border-border bg-card hover:bg-muted",
                    offFocus(s) && i !== index && "opacity-55")}>
                  <span className={cn("flex size-7 shrink-0 items-center justify-center rounded-full text-xs font-black",
                    i === index ? "bg-primary text-primary-foreground" : "bg-muted text-muted-foreground")}>{i + 1}</span>
                  <span className="min-w-0 flex-1 text-sm font-semibold">{str(s.nome) || "Sem nome"}</span>
                </button>
              </li>
            ))}
          </ol>

          <motion.div key={index} initial={{ opacity: 0, x: 14 }} animate={{ opacity: 1, x: 0 }}>
            <Card className="relative h-full space-y-5 overflow-hidden p-5 md:p-6">
              <Crosshair aria-hidden className="pointer-events-none absolute -top-10 -right-10 size-48 text-primary/10" />
              <div className="relative flex flex-wrap items-start justify-between gap-2">
                <div>
                  {offFocus(segment) && <Pill>Fora do foco</Pill>}
                  <h3 className="text-2xl font-black tracking-tight">{str(segment.nome) || "Sem nome"}</h3>
                </div>
                <Btn variant="ghost" onClick={() => onEdit(editItem(map, "segmentos", "Segmentos", SEGMENT, index))}>Editar</Btn>
              </div>
              <dl className="relative grid gap-4 sm:grid-cols-2">
                {([["Quantidade", segment.quantidade], ["Quanto gasta hoje", segment.ticket]] as const).map(([label, value]) => (
                  <div key={label} className="border-l-2 border-primary/40 pl-3">
                    <dt className="text-xs text-muted-foreground">{label}</dt>
                    <dd className="text-lg font-bold">{str(value) || "—"}</dd>
                  </div>
                ))}
              </dl>
              <div className="relative rounded-xl border border-red-500/30 bg-red-500/5 p-4">
                <Kicker className="text-red-500">Dor principal</Kicker>
                <p className="mt-1 text-base font-semibold">{str(segment.dor_principal) || "Dor ainda não mapeada."}</p>
              </div>
              <div className="relative rounded-xl border border-emerald-500/30 bg-emerald-500/5 p-4">
                <Kicker className="text-emerald-500">Canal de ataque</Kicker>
                <p className="mt-1 text-sm">{str(segment.canal) || "Canal ainda não definido."}</p>
              </div>
            </Card>
          </motion.div>
        </div>
      )}
    </Act>
  );
}
