"use client";

import { str, type Obj } from "@/lib/gestao/mapping";
import { BLOCKS, options } from "@/lib/gestao/product-insights";
import { cn } from "@/lib/utils";
import { AddButton, type BoardProps } from "./parts";

/** Matriz impacto × tipo: o quadrante de cima é onde atacar primeiro. */
export function Gaps({ rows, onOpen }: Pick<BoardProps, "onOpen"> & { rows: Obj[] }) {
  const types = options(BLOCKS.lacunas.fields, "tipo");
  const impacts = options(BLOCKS.lacunas.fields, "impacto");
  const items = rows.map((row, index) => ({ row, index }));
  const loose = items.filter(({ row }) => !types[str(row.tipo)] || !impacts[str(row.impacto)]);

  const card = ({ row, index }: { row: Obj; index: number }) => (
    <button key={index} type="button" onClick={() => onOpen("lacunas", index)}
      className="block w-full cursor-pointer rounded-xl border border-border bg-background p-2.5 text-left hover:border-primary/60">
      <span className="block text-sm font-semibold">{str(row.titulo) || "Sem título"}</span>
      {str(row.detalhe) && <span className="line-clamp-3 text-xs text-muted-foreground">{str(row.detalhe)}</span>}
    </button>
  );

  return (
    <div className="space-y-4">
      {Object.entries(impacts).map(([impact, impactLabel]) => (
        <section key={impact} className="space-y-2">
          <h3 className="text-xs font-bold tracking-widest text-muted-foreground uppercase">Impacto {impactLabel.toLowerCase()}</h3>
          <div className="grid gap-3 md:grid-cols-2">
            {Object.entries(types).map(([type, typeLabel]) => (
              <div key={type} className={cn("space-y-2 rounded-2xl border p-3", impact === "alto" ? "border-primary/50 bg-primary/5 shadow-lg shadow-primary/10" : "border-border bg-card")}>
                <h4 className="font-bold">{typeLabel}</h4>
                {items.filter(({ row }) => row.tipo === type && row.impacto === impact).map(card)}
                <AddButton onClick={() => onOpen("lacunas", rows.length, { tipo: type, impacto: impact })}>Adicionar</AddButton>
              </div>
            ))}
          </div>
        </section>
      ))}

      {loose.length > 0 && (
        <section className="space-y-2 rounded-2xl border border-amber-500/40 bg-amber-500/5 p-3">
          <h3 className="font-bold">Sem classificação · {loose.length}</h3>
          <p className="text-xs text-muted-foreground">Defina tipo e impacto para entrar na matriz.</p>
          <div className="grid gap-2 md:grid-cols-2">{loose.map(card)}</div>
        </section>
      )}
    </div>
  );
}
