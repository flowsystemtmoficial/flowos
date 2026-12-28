"use client";

// Arsenal: mapa de calor das funcionalidades, com a zona de cada uma.
import { X } from "lucide-react";
import { useState } from "react";
import { FEATURE_STATES } from "@/lib/gestao/mapping";
import { cn } from "@/lib/utils";
import { Btn, Card, inputClass } from "@/components/imobgrowth/app/ui";
import { Chips } from "../parts";
import { ZONES, countZones, percent, rivalState, type Rival, type Row, type State, type Zone } from "./model";

const CELL: Record<State, string> = {
  sim: "bg-emerald-500/20 text-emerald-600 font-bold",
  parcial: "bg-amber-500/20 text-amber-600 font-bold",
  nao: "bg-red-500/10 text-red-500",
  "": "text-muted-foreground/60",
};

const next = (state: State) => {
  const keys = Object.keys(FEATURE_STATES) as State[];
  return keys[(keys.indexOf(state) + 1) % keys.length];
};

export type ZoneFilter = Zone | "todas";

export function Matrix({ rows, rivals, filter, onFilter, busy, onAdd, onRemove, onOurs, onTheirs, onOpen }: {
  rows: Row[]; rivals: Rival[]; filter: ZoneFilter; onFilter: (f: ZoneFilter) => void; busy: boolean;
  onAdd: (name: string) => Promise<boolean>; onRemove: (row: Row) => void;
  onOurs: (row: Row, state: State) => void; onTheirs: (rival: Rival, row: Row, state: State) => void;
  onOpen: (name: string) => void;
}) {
  const [name, setName] = useState("");
  const count = countZones(rows);
  const options = {
    todas: `Todas (${rows.length})`,
    ...Object.fromEntries((Object.keys(ZONES) as Zone[]).filter((z) => count[z] || z === filter).map((z) => [z, `${ZONES[z].label} (${count[z]})`])),
  };
  const shown = filter === "todas" ? rows : rows.filter((r) => r.zone === filter);

  return (
    <Card className="space-y-3">
      <div id="arsenal" className="scroll-mt-28">
        <h2 className="font-bold">Arsenal</h2>
        <p className="text-xs text-muted-foreground">
          Clique numa célula para alternar ? → Sim → Parcial → Não. “Mercado” é a média dos rivais com informação
          (Sim = 1, Parcial = ½). Vantagem ou ponto cego quando nossa distância para o mercado passa de 35 pontos;
          terreno livre quando o mercado está abaixo de 35% e ainda não temos o Sim.
        </p>
      </div>

      <form className="flex gap-2" onSubmit={async (e) => {
        e.preventDefault();
        if (await onAdd(name.trim())) setName("");
      }}>
        <input className={inputClass} placeholder="Nova funcionalidade" aria-label="Nova funcionalidade" value={name} onChange={(e) => setName(e.target.value)} />
        <Btn type="submit" loading={busy}>Adicionar</Btn>
      </form>

      {!!rows.length && <Chips options={options} value={filter} onChange={(v) => onFilter(v as ZoneFilter)} />}

      {!!shown.length && (
        <div className="max-h-[36rem] overflow-auto rounded-xl border border-border">
          <table className="w-full border-separate border-spacing-0 text-sm">
            <thead>
              <tr className="text-xs text-muted-foreground">
                <th className="sticky left-0 top-0 z-30 w-40 min-w-40 border-b border-border bg-card p-2 text-left sm:w-64 sm:min-w-64">Funcionalidade</th>
                <th className="sticky left-40 top-0 z-30 w-20 min-w-20 border-x border-b border-x-primary/40 border-b-border bg-card p-2 font-black text-primary sm:left-64">Nós</th>
                {rivals.map((r) => (
                  <th key={r.name} className="sticky top-0 z-20 min-w-20 border-b border-border bg-card p-2">
                    <button type="button" className="cursor-pointer hover:text-foreground" onClick={() => onOpen(r.name)}>{r.name}</button>
                  </th>
                ))}
                <th className="sticky top-0 z-20 border-b border-border bg-card" />
              </tr>
            </thead>
            <tbody>
              {shown.map((row) => (
                <tr key={row.key}>
                  <td className="sticky left-0 z-10 border-b border-border bg-card p-2">
                    <div className="font-semibold leading-tight">{row.name}</div>
                    <div className="mt-1 flex flex-wrap items-center gap-x-2 gap-y-1 text-[10px]">
                      <span className="font-bold uppercase tracking-wider" style={{ color: ZONES[row.zone].color }}>{ZONES[row.zone].label}</span>
                      {row.market !== null && (
                        <span className="flex items-center gap-1 text-muted-foreground" title={`${row.have} de ${row.base} rivais com informação entregam`}>
                          <span className="h-1 w-12 overflow-hidden rounded-full bg-muted">
                            <span className="block h-full rounded-full bg-muted-foreground" style={{ width: percent(row.market) }} />
                          </span>
                          Mercado {percent(row.market)} · {row.have}/{row.base}
                        </span>
                      )}
                    </div>
                  </td>
                  <td className="sticky left-40 z-10 border-x border-b border-x-primary/40 border-b-border bg-card p-1 sm:left-64">
                    <Cell state={row.ours} busy={busy} label={`Nós: ${row.name}`} onClick={() => onOurs(row, next(row.ours))} />
                  </td>
                  {rivals.map((r) => {
                    const state = rivalState(r.raw, row.raw);
                    return (
                      <td key={r.name} className="border-b border-border p-1">
                        <Cell state={state} busy={busy} label={`${r.name}: ${row.name}`} onClick={() => onTheirs(r, row, next(state))} />
                      </td>
                    );
                  })}
                  <td className="border-b border-border">
                    <button type="button" disabled={busy} aria-label={`Remover ${row.name}`} onClick={() => onRemove(row)}
                      className="cursor-pointer p-2 text-muted-foreground hover:text-red-500"><X className="size-4" /></button>
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}
      {!!rows.length && !shown.length && <p className="text-sm text-muted-foreground">Nenhuma funcionalidade nesta zona.</p>}
    </Card>
  );
}

function Cell({ state, busy, label, onClick }: { state: State; busy: boolean; label: string; onClick: () => void }) {
  return (
    <button type="button" disabled={busy} onClick={onClick} aria-label={`${label}: ${FEATURE_STATES[state]}`}
      className={cn("h-9 w-full cursor-pointer rounded-md px-2 text-xs transition hover:ring-2 hover:ring-primary/50", CELL[state])}>
      {FEATURE_STATES[state]}
    </button>
  );
}
