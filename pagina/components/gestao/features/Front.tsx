"use client";

// Frente de batalha: o que consertar (vira tarefa) e o que já pode aparecer numa demonstração.
import { Check, Copy, ListPlus } from "lucide-react";
import { useState } from "react";
import { toast } from "sonner";
import { Btn, Card, copy } from "@/components/imobgrowth/app/ui";
import { P } from "@/lib/gestao/product";
import { cn } from "@/lib/utils";
import { visible, type Board, type Get, type Item } from "./model";

export function Front({ board, get, busy, onTask }: { board: Board; get: Get; busy: boolean; onTask: (item: Item) => void }) {
  const [tab, setTab] = useState<"fix" | "show">("fix");
  const items = visible(board.items, get);
  const broken = items.filter((i) => get(i.id).status === "problema").sort((a, b) => Number(b.critical) - Number(a.critical));
  const ready = items.filter((i) => get(i.id).status === "funciona");
  const groups = [...new Set(ready.map((i) => i.module))].map((module) => ({ module, items: ready.filter((i) => i.module === module) }));
  const script = `${P.name} ${board.surface}: o que já funciona\n\n${groups.map((g) => `${g.module}\n${g.items.map((i) => `- ${i.name}`).join("\n")}`).join("\n\n")}`;
  const tabs = [["fix", "Consertar", broken.length], ["show", "Pode mostrar", ready.length]] as const;

  return (
    <Card className="overflow-hidden p-0">
      <div className="flex flex-wrap items-center gap-2 border-b border-border p-3">
        {tabs.map(([key, label, count]) => (
          <button key={key} type="button" aria-pressed={tab === key} onClick={() => setTab(key)}
            className={cn("cursor-pointer rounded-lg px-3 py-1.5 text-sm font-bold", tab === key ? "bg-primary/15 text-primary" : "text-muted-foreground hover:bg-muted")}>
            {label} <span className="tabular-nums">({count})</span>
          </button>
        ))}
        {tab === "show" && ready.length > 0 && (
          <Btn variant="ghost" className="ml-auto" onClick={() => void copy(script, (m) => toast.success(m))}><Copy className="size-4" />Copiar roteiro</Btn>
        )}
      </div>

      {tab === "fix" ? (
        broken.length === 0 ? (
          <p className="px-4 py-6 text-sm text-muted-foreground">Nenhum problema registrado. A prova é o jeito de encontrar antes do cliente.</p>
        ) : (
          <ul className="divide-y divide-border">
            {broken.map((item) => {
              const { nota, tarefa } = get(item.id);
              return (
                <li key={item.id} className="flex flex-wrap items-center gap-3 px-4 py-3">
                  <span aria-hidden className={cn("h-10 w-1 shrink-0 rounded-full", item.critical ? "bg-red-500" : "bg-amber-500")} />
                  <span className="min-w-0 flex-1">
                    <span className="block text-sm font-semibold">{item.name}{item.critical && <span className="ml-2 text-xs font-bold text-red-500">essencial</span>}</span>
                    <span className="block text-xs break-words text-muted-foreground">{item.where}{nota ? ` · ${nota}` : ""}</span>
                  </span>
                  {tarefa ? (
                    <span className="inline-flex items-center gap-1 text-xs font-bold text-emerald-500"><Check className="size-3.5" />Nas tarefas</span>
                  ) : (
                    <Btn variant="ghost" disabled={busy} onClick={() => onTask(item)}><ListPlus className="size-4" />Virar tarefa</Btn>
                  )}
                </li>
              );
            })}
          </ul>
        )
      ) : ready.length === 0 ? (
        <p className="px-4 py-6 text-sm text-muted-foreground">Nada provado ainda. O que passar na prova vira seu roteiro de demonstração.</p>
      ) : (
        <div className="grid gap-4 p-4 sm:grid-cols-2 lg:grid-cols-3">
          {groups.map((g) => (
            <div key={g.module}>
              <h3 className="mb-1.5 text-xs font-bold tracking-widest text-muted-foreground uppercase">{g.module}</h3>
              <ul className="space-y-1 text-sm">
                {g.items.map((i) => <li key={i.id} className="flex gap-2"><Check className="mt-0.5 size-4 shrink-0 text-emerald-500" />{i.name}</li>)}
              </ul>
            </div>
          ))}
        </div>
      )}
    </Card>
  );
}
