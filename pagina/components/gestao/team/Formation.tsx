"use client";

// Campo de batalha: as cinco frentes em formação, todas ligadas à base.
import { Flag, Megaphone, Handshake, Headset, Hammer, Plus, type LucideIcon } from "lucide-react";
import { motion } from "motion/react";
import { cn } from "@/lib/utils";
import { Card, Pill } from "@/components/imobgrowth/app/ui";
import { STATES, initials, type Front, type FrontKey, type Row } from "./model";
import { P } from "@/lib/gestao/product";

const ICONS: Record<FrontKey, LucideIcon> = { produto: Hammer, marketing: Megaphone, vendas: Handshake, atendimento: Headset, gestao: Flag };
// Formação em seta: Vendas na ponta.
const OFFSETS = ["lg:pt-12", "lg:pt-6", "lg:pt-0", "lg:pt-6", "lg:pt-12"];

function Avatar({ row, color, ghost, onEdit }: { row: Row; color: string; ghost?: boolean; onEdit: (i: number) => void }) {
  const label = `${row.m.funcao}${row.m.nome ? ` · ${row.m.nome}` : ""}${ghost ? " (vaga)" : ""}`;
  return (
    <button type="button" title={label} aria-label={`Editar ${label}`} onClick={() => onEdit(row.i)}
      className={cn("flex size-10 cursor-pointer items-center justify-center rounded-full border-2 bg-card text-xs font-black transition hover:scale-110",
        ghost && "border-dashed opacity-60")}
      style={{ borderColor: color }}>
      {initials(row.m)}
    </button>
  );
}

export function Formation({ fronts, onEdit, onAdd }: { fronts: Front[]; onEdit: (i: number) => void; onAdd: (front: FrontKey) => void }) {
  return (
    <Card className="relative overflow-hidden p-4 md:p-6">
      <div aria-hidden className="pointer-events-none absolute inset-0 opacity-40 [background-image:linear-gradient(var(--border)_1px,transparent_1px),linear-gradient(90deg,var(--border)_1px,transparent_1px)] [background-size:2.5rem_2.5rem] [mask-image:radial-gradient(ellipse_at_center,black,transparent_75%)]" />
      <div className="relative">
        <h2 className="mb-4 text-xs font-bold uppercase tracking-[0.2em] text-muted-foreground">Campo de batalha</h2>
        <div className="grid gap-3 lg:grid-cols-5 lg:gap-x-3 lg:gap-y-0">
          {fronts.map((front, n) => {
            const Icon = ICONS[front.key];
            const { color, label } = STATES[front.state];
            const open = front.state === "descoberta";
            return (
              <motion.div key={front.key} className={cn("flex flex-col", OFFSETS[n])}
                initial={{ opacity: 0, y: 24 }} animate={{ opacity: 1, y: 0 }} transition={{ delay: n * 0.08 }}>
                <div className={cn("flex flex-col items-center gap-2 rounded-2xl border-2 bg-card p-3 text-center", open && "border-dashed")}
                  style={{ borderColor: color, boxShadow: `0 0 24px -10px ${color}` }}>
                  <span className="relative flex size-12 items-center justify-center rounded-full" style={{ backgroundColor: `${color}22`, color }}>
                    {open && <span aria-hidden className="absolute inset-0 rounded-full border-2 border-current motion-safe:animate-ping" />}
                    <Icon className="size-6" />
                  </span>
                  <div>
                    <p className="font-bold">{front.label}</p>
                    <p className="text-xs text-muted-foreground">{front.hint}</p>
                  </div>
                  <Pill color={color}>{label}</Pill>
                  <div className="flex flex-wrap justify-center gap-1.5">
                    {front.people.map((r) => <Avatar key={r.i} row={r} color={color} onEdit={onEdit} />)}
                    {front.hires.map((r) => <Avatar key={r.i} row={r} color={STATES.reforco.color} ghost onEdit={onEdit} />)}
                    <button type="button" aria-label={`Abrir vaga em ${front.label}`} title="Abrir vaga" onClick={() => onAdd(front.key)}
                      className="flex size-10 cursor-pointer items-center justify-center rounded-full border-2 border-dashed border-border text-muted-foreground hover:border-primary hover:text-primary">
                      <Plus className="size-4" />
                    </button>
                  </div>
                </div>
                <div aria-hidden className="mx-auto hidden min-h-6 w-0.5 flex-1 lg:block" style={{ backgroundColor: color }} />
              </motion.div>
            );
          })}
        </div>
        <div aria-hidden className="mx-[10%] hidden h-0.5 bg-primary/60 lg:block" />
        <div aria-hidden className="mx-auto hidden h-4 w-0.5 bg-primary/60 lg:block" />
        <p className="mx-auto mt-3 w-fit rounded-full border border-primary/50 bg-primary/15 px-5 py-1.5 text-sm font-black uppercase tracking-widest text-primary lg:mt-0">
          Base {P.name}
        </p>
      </div>
    </Card>
  );
}
