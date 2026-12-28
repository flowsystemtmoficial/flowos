"use client";

import { TriangleAlert } from "lucide-react";
import { Card } from "@/components/imobgrowth/app/ui";
import { str, type Obj } from "@/lib/gestao/mapping";
import { BLOCKS, nextStatus, options } from "@/lib/gestao/product-insights";
import { AddButton, StatusSeal, type BoardProps } from "./parts";

/** O fluxo de uso, com os pontos de atrito, e os requisitos para operar. */
export function Journey({ steps, requirements, onOpen, onPatch, busy }: BoardProps & { steps: Obj[]; requirements: Obj[] }) {
  const types = options(BLOCKS.requisitos.fields, "tipo");
  const items = requirements.map((row, index) => ({ row, index }));
  const groups = [...Object.entries(types), ["", "Sem tipo"] as const]
    .map(([key, label]) => ({ key, label, rows: items.filter(({ row }) => (types[str(row.tipo)] ? str(row.tipo) : "") === key) }))
    .filter((g) => g.rows.length);
  const frictions = steps.filter((s) => str(s.atrito)).length;

  return (
    <div className="grid items-start gap-3 lg:grid-cols-5">
      <Card className="space-y-3 lg:col-span-3">
        <div>
          <h3 className="font-bold">Jornada de uso</h3>
          <p className="text-xs text-muted-foreground">
            {frictions ? `${frictions} ${frictions === 1 ? "ponto" : "pontos"} de atrito: é onde se ganha a venda` : "O fluxo, passo a passo"}
          </p>
        </div>
        <ol>
          {steps.map((step, i) => (
            <li key={i} className="relative flex gap-3 pb-4">
              {i < steps.length - 1 && <span aria-hidden className="absolute top-8 bottom-0 left-4 w-px bg-border" />}
              <span className="flex size-8 shrink-0 items-center justify-center rounded-full border border-primary/40 bg-primary/15 text-sm font-black text-primary">{i + 1}</span>
              <button type="button" onClick={() => onOpen("como_funciona", i)} className="min-w-0 flex-1 cursor-pointer space-y-1 rounded-xl border border-border p-3 text-left hover:border-primary/60">
                <span className="block text-sm font-semibold">{str(step.passo) || "Sem nome"}</span>
                {str(step.acontece) && <span className="block text-xs text-muted-foreground">{str(step.acontece)}</span>}
                {str(step.atrito) && (
                  <span className="flex gap-1.5 rounded-lg bg-amber-500/10 px-2 py-1.5 text-xs text-amber-500">
                    <TriangleAlert className="mt-px size-3.5 shrink-0" />{str(step.atrito)}
                  </span>
                )}
              </button>
            </li>
          ))}
        </ol>
        <AddButton onClick={() => onOpen("como_funciona", steps.length)}>Adicionar passo</AddButton>
      </Card>

      <Card className="space-y-4 lg:col-span-2">
        <div>
          <h3 className="font-bold">Portões para operar</h3>
          <p className="text-xs text-muted-foreground">Integrações, equipamentos e obrigações legais</p>
        </div>
        {groups.map((group) => (
          <div key={group.key} className="space-y-2">
            <h4 className="text-xs font-bold tracking-widest text-muted-foreground uppercase">{group.label}</h4>
            {group.rows.map(({ row, index }) => (
              <div key={index} className="flex items-start gap-2 rounded-xl border border-border p-2.5 hover:border-primary/60">
                <button type="button" onClick={() => onOpen("requisitos", index)} className="min-w-0 flex-1 cursor-pointer text-left">
                  <span className="block text-sm font-semibold">{str(row.nome) || "Sem nome"}</span>
                  {str(row.detalhe) && <span className="line-clamp-2 text-xs text-muted-foreground">{str(row.detalhe)}</span>}
                </button>
                <StatusSeal status={row.situacao} name={str(row.nome)} disabled={busy}
                  onClick={() => onPatch("requisitos", index, { situacao: nextStatus(row.situacao) })} />
              </div>
            ))}
          </div>
        ))}
        <AddButton onClick={() => onOpen("requisitos", requirements.length)}>Adicionar requisito</AddButton>
      </Card>
    </div>
  );
}
