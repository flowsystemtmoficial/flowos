"use client";

// Sustentar: central de incidentes. Escolhe o que está acontecendo e segue o protocolo.
import { Search, Siren } from "lucide-react";
import { motion } from "motion/react";
import { useState } from "react";
import { Card, inputClass } from "@/components/imobgrowth/app/ui";
import { cn } from "@/lib/utils";
import { EditButton, Kicker } from "../market/parts";
import { escalates, isSituation, plain, sentences } from "./model";
import { CopyButton, focusRing, itemId, type ToolProps } from "./parts";

export function Support({ lines, focus, onEdit }: ToolProps) {
  const situations = lines.filter(isSituation);
  const rules = lines.filter((l) => !isSituation(l));
  const [picked, setPicked] = useState<number | null>(focus);
  const [term, setTerm] = useState("");
  const found = situations.filter((l) => plain(l.raw).includes(plain(term.trim())));
  const open = situations.find((l) => l.index === picked);
  const label = (title: string) => title.replace(/^quando\s+/i, "").replace(/^./, (c) => c.toUpperCase());

  return (
    <div className="grid items-start gap-4 lg:grid-cols-[minmax(0,1fr)_20rem]">
      <div className="space-y-4">
        <Card className="space-y-4 border-emerald-500/30 bg-linear-to-br from-emerald-500/10 to-card md:p-6">
          <h2 className="text-2xl font-black tracking-tight md:text-3xl">O que está acontecendo?</h2>
          <label className="relative block">
            <Search aria-hidden className="absolute top-2.5 left-3 size-4 text-muted-foreground" />
            <input className={cn(inputClass, "pl-9")} value={term} onChange={(e) => setTerm(e.target.value)}
              placeholder="Ex.: preço errado, bloqueado, cancelar" aria-label="Buscar situação" />
          </label>
          <div className="grid gap-2 sm:grid-cols-2">
            {found.map((l) => (
              <button key={l.index} id={itemId(l.index)} type="button" aria-pressed={picked === l.index} onClick={() => setPicked(l.index)}
                className={cn("flex cursor-pointer items-start justify-between gap-2 rounded-xl border p-3 text-left text-sm font-semibold transition",
                  picked === l.index ? "border-emerald-500 bg-emerald-500/20 shadow-[0_0_20px] shadow-emerald-500/20" : "border-border bg-card hover:border-emerald-500/60",
                  focusRing(focus === l.index))}>
                {label(l.title)}
                {escalates(l) && <Siren aria-label="Precisa escalar" className="size-4 shrink-0 text-amber-500" />}
              </button>
            ))}
          </div>
          {!found.length && <p className="text-sm text-muted-foreground">Nenhuma situação com esse termo.</p>}
        </Card>

        {open && (
          <motion.div key={open.index} initial={{ opacity: 0, y: 12 }} animate={{ opacity: 1, y: 0 }}>
            <Card className="space-y-4 border-emerald-500/50 md:p-6">
              <div className="flex items-start justify-between gap-3">
                <div className="space-y-1">
                  <Kicker className="text-emerald-500">Protocolo</Kicker>
                  <h3 className="text-xl font-black tracking-tight">{open.title}</h3>
                </div>
                <EditButton label="Editar protocolo" onClick={() => onEdit(open)} />
              </div>
              {escalates(open) && (
                <p className="inline-flex items-center gap-1.5 rounded-full border border-amber-500/40 bg-amber-500/10 px-3 py-1 text-xs font-black uppercase text-amber-500">
                  <Siren className="size-3.5" /> Escalar
                </p>
              )}
              <ol className="space-y-3">
                {sentences(open.body).map((s, i) => (
                  <li key={i} className="flex gap-3">
                    <span aria-hidden className="flex size-7 shrink-0 items-center justify-center rounded-full bg-emerald-500/15 text-xs font-black text-emerald-500">{i + 1}</span>
                    <p className="pt-1 text-sm leading-relaxed">{s}</p>
                  </li>
                ))}
              </ol>
              <CopyButton text={open.raw} label="Copiar protocolo" />
            </Card>
          </motion.div>
        )}
      </div>

      <div className="space-y-3">
        {rules.map((l) => (
          <div key={l.index} id={itemId(l.index)}>
            <Card className={cn("space-y-2", focusRing(focus === l.index))}>
              <div className="flex items-start justify-between gap-2">
                <Kicker className="text-emerald-500">{l.title || "Regra da casa"}</Kicker>
                <EditButton label="Editar regra" onClick={() => onEdit(l)} />
              </div>
              <p className="text-sm leading-relaxed text-muted-foreground">{l.body}</p>
            </Card>
          </div>
        ))}
      </div>
    </div>
  );
}
