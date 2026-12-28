"use client";

// Cartas de inimigo: o essencial de cada rival e como atacar.
import { MessageSquareWarning } from "lucide-react";
import { motion } from "motion/react";
import { useState } from "react";
import { str } from "@/lib/gestao/mapping";
import { money } from "@/lib/gestao/tenants";
import { Chips } from "../parts";
import { LEVELS, byThreat, percent, type Rival } from "./model";

const SORTS = { ameaca: "Ameaça", preco: "Preço", nome: "Nome" };
const COMPARE: Record<string, (a: Rival, b: Rival) => number> = {
  ameaca: byThreat,
  preco: (a, b) => (a.price ?? Infinity) - (b.price ?? Infinity) || a.name.localeCompare(b.name),
  nome: (a, b) => a.name.localeCompare(b.name),
};

export function Rivals({ rivals, onOpen }: { rivals: Rival[]; onOpen: (name: string) => void }) {
  const [sort, setSort] = useState("ameaca");
  if (!rivals.length) return null;

  return (
    <section className="space-y-3">
      <div className="flex flex-wrap items-center justify-between gap-2">
        <h2 className="font-bold">Cartas de inimigo</h2>
        <Chips options={SORTS} value={sort} onChange={setSort} />
      </div>
      <div className="grid gap-3 md:grid-cols-2 xl:grid-cols-3">
        {[...rivals].sort(COMPARE[sort]).map((r) => {
          const color = r.level ? LEVELS[r.level].color : "#64748B";
          const attack = str(r.raw.brecha);
          return (
            <motion.button layout key={r.name} type="button" onClick={() => onOpen(r.name)} whileHover={{ y: -4 }}
              className="relative flex cursor-pointer flex-col gap-3 overflow-hidden rounded-2xl border border-border bg-card p-4 text-left text-card-foreground hover:border-primary/60">
              <span aria-hidden className="absolute inset-x-0 top-0 h-1" style={{ backgroundColor: color }} />
              <div className="flex items-center gap-3">
                <span className="flex size-10 shrink-0 items-center justify-center rounded-xl text-lg font-black" style={{ color, backgroundColor: `${color}1f` }}>
                  {r.name.charAt(0).toUpperCase()}
                </span>
                <span className="min-w-0 flex-1">
                  <span className="block truncate text-base font-black">{r.name}</span>
                  <span className="block text-xs text-muted-foreground">{r.price === null ? "Preço oculto" : `A partir de ${money(r.price)}`}</span>
                </span>
                <Ring value={r.arsenal} color={color} />
              </div>
              <div className="flex flex-wrap items-center gap-2 text-[11px] font-bold uppercase tracking-wider">
                <span style={{ color }}>{r.level ? LEVELS[r.level].label : "Pouca informação"}</span>
                {r.complaints > 0 && (
                  <span className="flex items-center gap-1 text-muted-foreground">
                    <MessageSquareWarning className="size-3.5" /> {r.complaints} {r.complaints === 1 ? "reclamação" : "reclamações"}
                  </span>
                )}
              </div>
              <div className="text-sm">
                <span className="block text-[11px] font-bold uppercase tracking-wider text-primary">Como atacar</span>
                <span className="line-clamp-3">{attack || <span className="text-muted-foreground">Brecha ainda não registrada.</span>}</span>
              </div>
            </motion.button>
          );
        })}
      </div>
    </section>
  );
}

/** Anel de arsenal: quanto das funcionalidades conhecidas ele entrega. */
export function Ring({ value, color }: { value: number | null; color: string }) {
  return (
    <span className="relative flex size-12 shrink-0 items-center justify-center" title="Arsenal">
      <svg viewBox="0 0 36 36" className="absolute inset-0 -rotate-90" aria-hidden>
        <circle cx="18" cy="18" r="15.9" fill="none" strokeWidth="3" className="stroke-muted" />
        {value !== null && <circle cx="18" cy="18" r="15.9" fill="none" stroke={color} strokeWidth="3" strokeLinecap="round" pathLength={100} strokeDasharray={`${value * 100} 100`} />}
      </svg>
      <span className="text-[11px] font-black tabular-nums">{value === null ? "?" : percent(value)}</span>
    </span>
  );
}
