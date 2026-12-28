"use client";

import { str, type Obj } from "@/lib/gestao/mapping";
import { nextStatus, readinessColor, score } from "@/lib/gestao/product-insights";
import { PRIORITIES } from "@/lib/gestao/prompts/product-map";
import { AddButton, Bar, StatusSeal, type BoardProps } from "./parts";

const HINTS: Record<string, string> = {
  essencial: "Sem isso não se vende",
  diferencial: "O que faz escolher a gente",
  depois: "Fica para a próxima",
};

/** Funcionalidades em três frentes, com triagem para o que ainda não tem prioridade. */
export function Arsenal({ rows, onOpen, onPatch, busy }: BoardProps & { rows: Obj[] }) {
  const items = rows.map((row, index) => ({ row, index }));
  const triage = items.filter(({ row }) => !PRIORITIES[str(row.prioridade)]);

  return (
    <div className="space-y-4">
      {triage.length > 0 && (
        <section className="rounded-2xl border border-amber-500/40 bg-amber-500/5 p-4">
          <h3 className="font-bold">Triagem · {triage.length} sem prioridade</h3>
          <p className="text-xs text-muted-foreground">Decida onde cada uma entra para ela contar na prontidão.</p>
          <ul className="mt-3 grid gap-2 md:grid-cols-2">
            {triage.map(({ row, index }) => (
              <li key={index} className="flex flex-wrap items-center gap-2 rounded-xl border border-border bg-card p-2">
                <button type="button" onClick={() => onOpen("funcionalidades", index)} className="min-w-32 flex-1 cursor-pointer text-left text-sm font-semibold hover:text-primary">
                  {str(row.nome) || "Sem nome"}
                </button>
                {Object.entries(PRIORITIES).map(([key, label]) => (
                  <button key={key} type="button" disabled={busy} onClick={() => onPatch("funcionalidades", index, { prioridade: key })}
                    className="cursor-pointer rounded-full border border-border px-2 py-0.5 text-xs hover:border-primary hover:bg-primary/10 disabled:cursor-wait disabled:opacity-60">
                    {label}
                  </button>
                ))}
              </li>
            ))}
          </ul>
        </section>
      )}

      <div className="grid items-start gap-3 lg:grid-cols-3">
        {Object.entries(PRIORITIES).map(([priority, label]) => {
          const column = items.filter(({ row }) => row.prioridade === priority);
          const done = score(column.map((c) => c.row));
          return (
            <section key={priority} className="space-y-2 rounded-2xl border border-border bg-card p-3">
              <div className="flex items-baseline justify-between gap-2">
                <h3 className="font-bold">{label}</h3>
                <span className="text-sm font-black tabular-nums" style={{ color: readinessColor(done) }}>{done === null ? "—" : `${done}%`}</span>
              </div>
              <p className="text-xs text-muted-foreground">{HINTS[priority]}</p>
              <Bar value={done ?? 0} color={readinessColor(done)} />
              <ul className="space-y-2 pt-1">
                {column.map(({ row, index }) => (
                  <li key={index} className="flex items-start gap-2 rounded-xl border border-border bg-background p-2.5 hover:border-primary/60">
                    <button type="button" onClick={() => onOpen("funcionalidades", index)} className="min-w-0 flex-1 cursor-pointer text-left">
                      <span className="block text-sm font-semibold">{str(row.nome) || "Sem nome"}</span>
                      {str(row.dor) && <span className="line-clamp-2 text-xs text-muted-foreground">{str(row.dor)}</span>}
                    </button>
                    <StatusSeal status={row.situacao} name={str(row.nome)} disabled={busy}
                      onClick={() => onPatch("funcionalidades", index, { situacao: nextStatus(row.situacao) })} />
                  </li>
                ))}
              </ul>
              <AddButton onClick={() => onOpen("funcionalidades", rows.length, { prioridade: priority })}>Adicionar</AddButton>
            </section>
          );
        })}
      </div>
    </div>
  );
}
