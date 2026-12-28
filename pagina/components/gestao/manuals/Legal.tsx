"use client";

// Proteger: o que já está fechado, o que depende de advogado e a lista para mandar a ele.
import { ShieldAlert, ShieldCheck } from "lucide-react";
import { motion } from "motion/react";
import { Btn, Card } from "@/components/imobgrowth/app/ui";
import { P } from "@/lib/gestao/product";
import { cn } from "@/lib/utils";
import { EditButton, Kicker } from "../market/parts";
import { needsReview, type Line } from "./model";
import { CopyButton, focusRing, itemId, type ToolProps } from "./parts";

export function Legal({ lines, focus, onEdit, onValidate, busy }: ToolProps & { onValidate: (line: Line) => void; busy: boolean }) {
  const pending = lines.filter(needsReview);
  const done = lines.length - pending.length;
  const percent = lines.length ? Math.round((done / lines.length) * 100) : 0;
  const memo = `${P.name}: itens para validar com o advogado\n\n${pending.map((l, i) => `${i + 1}. ${l.raw}`).join("\n\n")}`;

  return (
    <div className="space-y-4">
      <Card className="flex flex-wrap items-center gap-5 border-violet-500/30 bg-linear-to-br from-violet-500/15 to-card md:p-6">
        <div className="relative size-28 shrink-0">
          <svg viewBox="0 0 36 36" className="size-full -rotate-90" aria-hidden>
            <circle cx="18" cy="18" r="15.9" fill="none" strokeWidth="3" className="stroke-muted" />
            <motion.circle cx="18" cy="18" r="15.9" fill="none" strokeWidth="3" strokeLinecap="round" pathLength={100} className="stroke-violet-500"
              strokeDasharray="100" initial={{ strokeDashoffset: 100 }} animate={{ strokeDashoffset: 100 - percent }} transition={{ duration: 1 }} />
          </svg>
          <span className="absolute inset-0 flex items-center justify-center text-2xl font-black tabular-nums">{percent}%</span>
        </div>
        <div className="min-w-0 flex-1 space-y-2">
          <h2 className="text-2xl font-black tracking-tight">
            {pending.length ? `${pending.length} ${pending.length === 1 ? "ponto aberto" : "pontos abertos"} no escudo` : "Escudo fechado"}
          </h2>
          <p className="text-sm text-muted-foreground">{done} de {lines.length} itens sem pendência. O que tem “(validar)” depende de advogado.</p>
          {!!pending.length && <CopyButton text={memo} label="Copiar pendências" />}
        </div>
      </Card>

      <div className="grid gap-3 lg:grid-cols-2">
        {[...pending, ...lines.filter((l) => !needsReview(l))].map((l) => {
          const open = needsReview(l);
          const Icon = open ? ShieldAlert : ShieldCheck;
          return (
            <div key={l.index} id={itemId(l.index)}>
              <Card className={cn("h-full space-y-2", open ? "border-amber-500/40" : "border-violet-500/30", focusRing(focus === l.index))}>
                <div className="flex items-start gap-2">
                  <Icon aria-hidden className={cn("mt-0.5 size-5 shrink-0", open ? "text-amber-500" : "text-violet-500")} />
                  <h3 className="flex-1 font-bold">{l.title || "Regra"}</h3>
                  <EditButton label="Editar regra" onClick={() => onEdit(l)} />
                </div>
                <p className="text-sm leading-relaxed text-muted-foreground">{l.body}</p>
                {open && (
                  <div className="flex flex-wrap items-center justify-between gap-2 pt-1">
                    <Kicker className="text-amber-500">A validar</Kicker>
                    <Btn variant="ghost" className="px-2.5 py-1 text-xs" disabled={busy} onClick={() => onValidate(l)}>Marcar como validado</Btn>
                  </div>
                )}
              </Card>
            </div>
          );
        })}
      </div>
    </div>
  );
}
