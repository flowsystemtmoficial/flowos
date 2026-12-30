"use client";

import { Card } from "@/components/imobgrowth/app/ui";
import { cn } from "@/lib/utils";
import { STATUS, visible, type Board, type Get } from "./model";

/** O produto inteiro de relance: um ponto por funcionalidade. */
export function Constellation({ board, get, onPick }: { board: Board; get: Get; onPick: (id: string) => void }) {
  const { surface } = board;
  const items = visible(board.items, get);
  const modules = [...new Set(items.map((i) => i.module))];
  return (
    <Card className="space-y-4">
      <div className="flex flex-wrap items-baseline justify-between gap-2">
        <div>
          <h2 className="text-lg font-bold tracking-tight">Constelação do {surface}</h2>
          <p className="text-xs text-muted-foreground">Cada ponto é uma funcionalidade. Os contornados são essenciais. Clique para abrir.</p>
        </div>
        <ul className="flex flex-wrap gap-3 text-xs text-muted-foreground">
          {Object.values(STATUS).filter((s) => s !== STATUS.fora).map((s) => (
            <li key={s.label} className="flex items-center gap-1.5"><span className="size-2.5 rounded-sm" style={{ backgroundColor: s.color }} />{s.label}</li>
          ))}
        </ul>
      </div>
      <div className="flex flex-wrap gap-x-6 gap-y-4">
        {modules.map((module) => (
          <div key={module} className="space-y-1.5">
            <p className="text-[10px] font-bold tracking-widest text-muted-foreground uppercase">{module}</p>
            <div className="flex max-w-48 flex-wrap gap-1.5">
              {items.filter((i) => i.module === module).map((i) => {
                const { status } = get(i.id);
                const { color, label } = STATUS[status];
                return (
                  <button key={i.id} type="button" onClick={() => onPick(i.id)} title={`${i.name} · ${label}`}
                    aria-label={`${i.name}: ${label}${i.critical ? ", essencial" : ""}`}
                    className={cn("size-5 cursor-pointer rounded-[5px] transition-transform hover:scale-150 focus-visible:scale-150 motion-reduce:transition-none",
                      i.critical && "ring-1 ring-foreground/70 ring-offset-2 ring-offset-card")}
                    style={{ backgroundColor: status === "nao_testado" ? `${color}55` : color, boxShadow: status === "nao_testado" ? undefined : `0 0 10px ${color}88` }} />
                );
              })}
            </div>
          </div>
        ))}
      </div>
    </Card>
  );
}
