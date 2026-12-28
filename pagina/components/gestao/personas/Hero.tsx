"use client";

// Herói "Quem compra": a pessoa, o problema central e o preço de não fazer nada.
import { Copy, Flame, Pencil, Trash2, UserRound } from "lucide-react";
import { motion } from "motion/react";
import { useState } from "react";
import { toast } from "sonner";
import { money } from "@/lib/gestao/tenants";
import { str, type Obj } from "@/lib/gestao/mapping";
import { Btn, Card, copy } from "@/components/imobgrowth/app/ui";
import { completeness, identity, labelOf, sheet, type Edit } from "./model";
import { Blank } from "./parts";

const MONEY = /(R\$\s?\d+(?:[.,]\d+)*(?:\s(?:mil|milhão|milhões))?)/g;

export function Hero({ persona, monthly, niche, busy, onEdit, onRemove }: {
  persona: Obj; monthly: number; niche: string; busy: boolean; onEdit: Edit; onRemove: () => void;
}) {
  const [open, setOpen] = useState(false);
  const who = identity(persona);
  const { percent, missing } = completeness(persona);
  const profile = str(persona.profile), problem = str(persona.central_problem), cost = str(persona.inaction_cost);

  return (
    <Card className="relative overflow-hidden border-primary/40 bg-gradient-to-br from-primary/20 via-card to-card p-5 md:p-8">
      <div aria-hidden className="pointer-events-none absolute -right-24 -top-24 size-96 rounded-full bg-primary/20 blur-3xl" />
      <div className="relative space-y-6">
        <div className="flex flex-wrap items-center justify-between gap-3">
          <span className="flex items-center gap-2 text-xs font-bold uppercase tracking-[0.2em] text-primary">
            <UserRound className="size-4" /> Sala do Cliente
          </span>
          <div className="flex flex-wrap gap-2">
            <Btn variant="ghost" onClick={() => onEdit()}><Pencil className="size-4" /> Editar</Btn>
            <Btn variant="ghost" onClick={() => void copy(sheet(persona), (m) => toast.success(m))}><Copy className="size-4" /> Copiar ficha</Btn>
            <Btn variant="danger" disabled={busy} aria-label="Excluir persona" title="Excluir persona" onClick={onRemove}><Trash2 className="size-4" /></Btn>
          </div>
        </div>

        <div className="grid gap-6 lg:grid-cols-[1fr_22rem]">
          <div className="min-w-0 space-y-4">
            <div className="flex items-center gap-4">
              <Monogram initials={who.initials} percent={percent} />
              <div className="min-w-0">
                <h2 className="text-3xl font-black leading-tight tracking-tight md:text-4xl">{who.name}</h2>
                {who.role && <p className="text-sm text-muted-foreground">{who.role}</p>}
                <p className="mt-1 text-xs font-bold text-primary" title={missing.map(labelOf).join(", ")}>
                  Ficha {percent}% completa
                </p>
              </div>
            </div>
            {!!missing.length && (
              <button type="button" onClick={() => onEdit(missing)} className="cursor-pointer text-xs text-muted-foreground underline hover:text-foreground">
                Completar {missing.length === 1 ? "o campo que falta" : `os ${missing.length} campos que faltam`}
              </button>
            )}
            {profile ? (
              <div>
                <p className={open ? "text-sm leading-relaxed" : "line-clamp-3 text-sm leading-relaxed"}>{profile}</p>
                {profile.length > 220 && (
                  <button type="button" aria-expanded={open} onClick={() => setOpen(!open)} className="cursor-pointer text-xs font-bold text-primary">
                    {open ? "Ver menos" : "Ver perfil inteiro"}
                  </button>
                )}
              </div>
            ) : <Blank field="profile" onEdit={onEdit} />}
          </div>

          <div className="flex flex-col justify-center rounded-2xl border border-red-500/40 bg-red-500/5 p-5">
            <span className="flex items-center gap-2 text-xs font-bold uppercase tracking-[0.2em] text-red-500">
              <Flame className="size-4" /> Preço de não fazer nada
            </span>
            {monthly > 0 ? (
              <>
                <p className="mt-3 text-4xl font-black leading-none tracking-tighter tabular-nums text-red-500 md:text-5xl">{money(monthly * 12)}</p>
                <p className="mt-1 text-sm font-semibold">por ano · {money(monthly)} por mês</p>
                {cost && <p className="mt-3 text-xs text-muted-foreground">{cost}</p>}
                {niche && <p className="mt-2 text-[11px] text-muted-foreground">Conta do nicho em foco: {niche}.</p>}
              </>
            ) : cost ? (
              <p className="mt-3 text-xl font-bold leading-snug">
                {cost.split(MONEY).map((part, i) => (i % 2 ? <span key={i} className="font-black text-red-500">{part}</span> : part))}
              </p>
            ) : <Blank field="inaction_cost" onEdit={onEdit} className="mt-3" />}
          </div>
        </div>

        {problem ? (
          <blockquote className="border-l-4 border-primary pl-4">
            <p className="text-[11px] font-black uppercase tracking-[0.2em] text-muted-foreground">Problema central</p>
            <p className="text-xl font-black leading-snug tracking-tight md:text-3xl">{problem}</p>
          </blockquote>
        ) : <Blank field="central_problem" onEdit={onEdit} />}
      </div>
    </Card>
  );
}

/** Iniciais dentro do anel de completude da ficha. */
function Monogram({ initials, percent }: { initials: string; percent: number }) {
  return (
    <div className="relative grid size-24 shrink-0 place-items-center md:size-28">
      <svg aria-hidden viewBox="0 0 100 100" className="absolute inset-0 -rotate-90 text-primary">
        <circle cx="50" cy="50" r="46" fill="none" stroke="currentColor" strokeWidth="5" className="opacity-15" />
        <motion.circle cx="50" cy="50" r="46" fill="none" stroke="currentColor" strokeWidth="5" strokeLinecap="round"
          initial={{ pathLength: 0 }} animate={{ pathLength: percent / 100 }} transition={{ duration: 0.8 }} />
      </svg>
      <span className="grid size-[78%] place-items-center rounded-full bg-primary text-2xl font-black text-primary-foreground md:text-3xl">{initials}</span>
    </div>
  );
}
