"use client";

import { Lock, Play, ShieldCheck, Swords } from "lucide-react";
import { Card } from "@/components/imobgrowth/app/ui";
import { AMBER, GREEN, RED } from "@/lib/gestao/product-insights";
import { cn } from "@/lib/utils";
import { Bar } from "../product-room/parts";
import { stats, visible, type Board, type Get } from "./model";

/** As estações de um dia de restaurante. Clicar filtra o inventário. */
export function Route({ board, get, active, onSelect, onProve }: {
  board: Board; get: Get; active: string; onSelect: (station: string) => void; onProve: (station: string) => void;
}) {
  return (
    <section aria-label="Rota do turno" className="space-y-2">
      <h2 className="text-lg font-bold tracking-tight">Rota do turno</h2>
      <ol className="grid gap-3 sm:grid-cols-2 xl:grid-cols-4">
        {board.stations.map(({ name, modules }, i) => {
          const s = stats(board.items.filter((item) => item.station === name), get);
          const seal = s.broken
            ? { label: "Travada", color: RED, icon: Lock }
            : s.criticalWorks === s.critical
              ? { label: "Liberada", color: GREEN, icon: ShieldCheck }
              : { label: "Em prova", color: AMBER, icon: Swords };
          return (
            <li key={name}>
              <Card className={cn("flex h-full flex-col gap-3 p-3 transition-colors", active === name && "border-primary bg-primary/5")}>
                <button type="button" aria-pressed={active === name} onClick={() => onSelect(active === name ? "" : name)}
                  className="flex-1 cursor-pointer space-y-2 text-left">
                  <span className="flex items-center justify-between gap-2">
                    <span className="text-3xl font-black text-muted-foreground/40 tabular-nums">{i + 1}</span>
                    <span className="inline-flex items-center gap-1 rounded-full px-2 py-1 text-xs font-bold" style={{ color: seal.color, backgroundColor: `${seal.color}22` }}>
                      <seal.icon className="size-3.5" />{seal.label}
                    </span>
                  </span>
                  <span className="block font-bold">{name}</span>
                  <span className="block text-xs text-muted-foreground">{modules.filter((m) => visible(board.items, get).some((item) => item.module === m)).join(" · ")}</span>
                </button>
                <Bar value={s.total ? (s.works / s.total) * 100 : 0} color={seal.color} />
                <div className="flex items-center justify-between gap-2">
                  <span className="text-xs tabular-nums text-muted-foreground">{s.works} de {s.total} funcionam</span>
                  <button type="button" onClick={() => onProve(name)} aria-label={`Provar ${name}`}
                    className="inline-flex cursor-pointer items-center gap-1 rounded-md px-2 py-1 text-xs font-bold text-primary hover:bg-primary/10">
                    <Play className="size-3" />Provar
                  </button>
                </div>
              </Card>
            </li>
          );
        })}
      </ol>
    </section>
  );
}
