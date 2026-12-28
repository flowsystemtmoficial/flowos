"use client";

import { ExternalLink, MessageSquareWarning } from "lucide-react";
import { Card } from "@/components/imobgrowth/app/ui";
import { str, texts, type Obj } from "@/lib/gestao/mapping";
import { GREEN, RED, price } from "@/lib/gestao/product-insights";
import { cn } from "@/lib/utils";
import { AddButton, type BoardProps } from "./parts";

const brl = (v: number) => v.toLocaleString("pt-BR", { style: "currency", currency: "BRL" });

/** Régua de preços e um cartão por concorrente, com as reclamações como brechas. */
export function Battlefield({ rows, ourPrice, onOpen }: Pick<BoardProps, "onOpen"> & { rows: Obj[]; ourPrice: unknown }) {
  const mine = price(ourPrice);
  const ladder = [
    ...rows.map((r) => ({ name: str(r.nome), value: price(r.preco), ours: false })),
    { name: "Nós", value: mine, ours: true },
  ].filter((e): e is { name: string; value: number; ours: boolean } => e.value !== null)
    .sort((a, b) => a.value - b.value);
  const max = Math.max(1, ...ladder.map((e) => e.value));

  return (
    <div className="space-y-3">
      {ladder.length >= 2 && (
        <Card className="space-y-3">
          <div>
            <h3 className="font-bold">Régua de preços</h3>
            <p className="text-xs text-muted-foreground">
              Menor valor citado em cada preço; confira se é mensal ou único.{mine === null && " Preencha o nosso preço na ficha para entrar na régua."}
            </p>
          </div>
          <ul className="space-y-1.5">
            {ladder.map((e, i) => (
              <li key={i} className="grid grid-cols-[7rem_minmax(0,1fr)_6rem] items-center gap-2 text-xs sm:grid-cols-[10rem_minmax(0,1fr)_7rem]">
                <span className={cn("truncate", e.ours && "font-black text-primary")} title={e.name}>{e.name}</span>
                <span className="h-3 overflow-hidden rounded-full bg-muted">
                  <span className={cn("block h-full rounded-full", e.ours ? "bg-primary" : "bg-muted-foreground/40")} style={{ width: `${(e.value / max) * 100}%` }} />
                </span>
                <span className={cn("text-right tabular-nums", e.ours && "font-black text-primary")}>{brl(e.value)}</span>
              </li>
            ))}
          </ul>
        </Card>
      )}

      <div className="grid gap-3 md:grid-cols-2 xl:grid-cols-3">
        {rows.map((row, i) => {
          const complaints = texts(row.reclamacoes);
          const site = str(row.site);
          return (
            <Card key={i} className="flex flex-col gap-2 hover:border-primary/60">
              <div className="flex items-start justify-between gap-2">
                <button type="button" onClick={() => onOpen("mercado", i)} className="min-w-0 cursor-pointer text-left">
                  <span className="block font-bold">{str(row.nome) || "Sem nome"}</span>
                  {str(row.preco) && <span className="block text-xs text-muted-foreground">{str(row.preco)}</span>}
                </button>
                {/^https?:\/\//.test(site) && (
                  <a href={site} target="_blank" rel="noopener noreferrer" aria-label={`Site de ${str(row.nome)}`} className="shrink-0 text-muted-foreground hover:text-primary">
                    <ExternalLink className="size-4" />
                  </a>
                )}
              </div>
              <button type="button" onClick={() => onOpen("mercado", i)} className="flex flex-1 cursor-pointer flex-col justify-start gap-2 text-left text-xs">
                {str(row.forca) && <span className="block border-l-2 pl-2" style={{ borderColor: RED }}><b>Força deles:</b> {str(row.forca)}</span>}
                {str(row.fraqueza) && <span className="block border-l-2 pl-2" style={{ borderColor: GREEN }}><b>Nossa entrada:</b> {str(row.fraqueza)}</span>}
                {complaints.length > 0 && (
                  <span className="block space-y-1 rounded-lg bg-amber-500/10 p-2">
                    <span className="flex items-center gap-1.5 font-bold text-amber-500">
                      <MessageSquareWarning className="size-3.5" />{complaints.length} {complaints.length === 1 ? "reclamação" : "reclamações"}
                    </span>
                    {complaints.slice(0, 3).map((c, j) => <span key={j} className="line-clamp-2 break-words text-muted-foreground">{c}</span>)}
                  </span>
                )}
              </button>
            </Card>
          );
        })}
      </div>
      <AddButton onClick={() => onOpen("mercado", rows.length)}>Adicionar concorrente</AddButton>
    </div>
  );
}
