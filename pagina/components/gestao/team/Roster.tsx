"use client";

// Elenco de quem já joga e vagas ainda bloqueadas.
import { Check, Crown, Lock, Pencil, Plus } from "lucide-react";
import { motion } from "motion/react";
import { money } from "@/lib/gestao/tenants";
import { Btn, Card, Pill } from "@/components/imobgrowth/app/ui";
import { breakEven, type Unit } from "../costs/model";
import { Avatar } from "../parts";
import { AREAS, BONDS, FRONTS, costLabel, covers, initials, lastAccess, toInput, type Row } from "./model";

/** Jornada cheia de referência para a barra de energia. */
const FULL_WEEK = 44;

const Fronts = ({ row }: { row: Row }) => (
  <div className="flex flex-wrap gap-1">
    {FRONTS.filter((f) => covers(row.m, f.key)).map((f) => <Pill key={f.key} color="#38BDF8">{f.label}</Pill>)}
    {!row.m.frentes?.length && <Pill color="#F87171">Sem frente marcada</Pill>}
  </div>
);

export function Roster({ rows, onEdit }: { rows: Row[]; onEdit: (i: number) => void }) {
  return (
    <section className="space-y-3">
      <h2 className="text-lg font-black tracking-tight">Elenco <span className="text-muted-foreground">({rows.length})</span></h2>
      {!rows.length && <p className="text-sm text-muted-foreground">Ninguém em campo ainda.</p>}
      <div className="grid gap-3 md:grid-cols-2 xl:grid-cols-3">
        {rows.map((row) => {
          const { m, i, user } = row;
          return (
            <motion.button key={i} type="button" onClick={() => onEdit(i)} whileHover={{ y: -4 }} className="cursor-pointer text-left">
              <Card className="relative h-full space-y-3 overflow-hidden bg-gradient-to-br from-primary/10 via-card to-card hover:border-primary/60">
                <Pencil className="absolute right-3 top-3 size-4 text-muted-foreground" />
                <div className="flex items-center gap-3 pr-6">
                  <span className="relative flex size-14 shrink-0 items-center justify-center rounded-2xl bg-primary/20 text-lg font-black text-primary">
                    {user?.photoUrl ? <Avatar name={user.name} url={user.photoUrl} /> : initials(m)}
                    {m.lider && <Crown aria-label="Lidera a área" className="absolute -right-1.5 -top-1.5 size-5 rotate-12 fill-amber-400 text-amber-500" />}
                  </span>
                  <div className="min-w-0">
                    <p className="truncate font-bold">{m.funcao}</p>
                    <p className="truncate text-xs text-muted-foreground">{[m.nome || user?.name, BONDS[m.vinculo], AREAS[m.area]].filter(Boolean).join(" · ")}</p>
                    {user && <p className="truncate text-xs text-muted-foreground">{user.email} · {lastAccess(user.lastSeen)}</p>}
                  </div>
                </div>
                <div className="space-y-1">
                  <div className="flex justify-between text-xs">
                    <span className="text-muted-foreground">Energia semanal</span>
                    <b className="tabular-nums">{m.horasSemana ? `${toInput(m.horasSemana)}h` : "não informada"}</b>
                  </div>
                  <div className="h-2 overflow-hidden rounded-full bg-muted">
                    <motion.div className="h-full rounded-full bg-primary" initial={{ width: 0 }}
                      animate={{ width: `${Math.min(100, ((m.horasSemana || 0) / FULL_WEEK) * 100)}%` }} />
                  </div>
                </div>
                <Fronts row={row} />
                {!!m.habilidades?.length && <p className="text-sm">{m.habilidades.join(", ")}</p>}
                {(m.disponibilidade || m.custoMensal > 0 || !!m.percentualMrr) && (
                  <p className="text-xs text-muted-foreground">
                    {[m.disponibilidade, m.custoMensal || m.percentualMrr ? costLabel(m) : ""].filter(Boolean).join(" · ")}
                  </p>
                )}
              </Card>
            </motion.button>
          );
        })}
      </div>
    </section>
  );
}

export function Openings({ rows, unit, busy, onEdit, onHire, onNew }: {
  rows: Row[]; unit: Unit | null; busy: boolean; onEdit: (i: number) => void; onHire: (i: number) => void; onNew: () => void;
}) {
  return (
    <section className="space-y-3">
      <h2 className="text-lg font-black tracking-tight">Vagas a desbloquear <span className="text-muted-foreground">({rows.length})</span></h2>
      <div className="grid gap-3 md:grid-cols-2 xl:grid-cols-3">
        {rows.map((row) => {
          const { m, i } = row;
          const need = unit && !m.percentualMrr && m.custoMensal > 0 ? breakEven(m.custoMensal, unit) : null;
          return (
            <Card key={i} className="flex flex-col gap-3 border-2 border-dashed border-sky-500/40">
              <button type="button" onClick={() => onEdit(i)} className="flex cursor-pointer items-center gap-3 text-left">
                <span className="flex size-14 shrink-0 items-center justify-center rounded-2xl bg-sky-500/15 text-sky-500"><Lock className="size-6" /></span>
                <span className="min-w-0">
                  <span className="block truncate font-bold">{m.funcao}</span>
                  <span className="block truncate text-xs text-muted-foreground">
                    {[m.quando ? `Entrada: ${m.quando}` : "Sem data", BONDS[m.vinculo], AREAS[m.area]].join(" · ")}
                  </span>
                </span>
              </button>
              <Fronts row={row} />
              <div>
                <p className="text-2xl font-black tabular-nums">{money(m.custoMensal || 0)}<span className="text-sm font-semibold text-muted-foreground">/mês</span></p>
                {!!m.percentualMrr && <p className="text-sm text-muted-foreground">{toInput(m.percentualMrr)}% do MRR</p>}
                {need != null && <p className="text-sm text-amber-500">{need} {need === 1 ? "cliente paga" : "clientes pagam"} este salário.</p>}
              </div>
              <Btn variant="ghost" className="mt-auto" disabled={busy} onClick={() => onHire(i)}><Check className="size-4" /> Contratei</Btn>
            </Card>
          );
        })}
        <button type="button" onClick={onNew}
          className="flex min-h-40 cursor-pointer flex-col items-center justify-center gap-2 rounded-2xl border-2 border-dashed border-border text-sm font-semibold text-muted-foreground transition hover:border-primary hover:text-primary">
          <Plus className="size-7" /> Planejar contratação
        </button>
      </div>
    </section>
  );
}
