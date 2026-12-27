"use client";

// Anatomia do kit (quanto cada peça sustenta) e simulador de campanha (o que comprar para entregar N kits).
import { motion } from "motion/react";
import { Copy, ExternalLink, Puzzle, Target } from "lucide-react";
import { useState } from "react";
import { toast } from "sonner";
import { toNumber } from "@/lib/gestao/business";
import { money } from "@/lib/gestao/tenants";
import { cn } from "@/lib/utils";
import { Btn, Card, copy, inputClass } from "@/components/imobgrowth/app/ui";
import { openLink, qty } from "../investments/model";
import { shoppingFor, unitOf, type Part } from "./model";

export function Anatomy({ parts, kits }: { parts: Part[]; kits: number }) {
  const max = Math.max(1, ...parts.map((p) => p.capacity));
  return (
    <Card className="space-y-4 p-5">
      <div>
        <h2 className="flex items-center gap-2 text-lg font-black"><Puzzle className="size-5 text-primary" /> Anatomia do kit</h2>
        <p className="text-xs text-muted-foreground">Quantos kits cada peça sustenta. A menor barra manda no resultado.</p>
      </div>
      <ul className="space-y-3">
        {[...parts].sort((a, b) => a.capacity - b.capacity).map((part, n) => {
          const bottleneck = part.capacity === kits;
          const color = bottleneck ? (kits > 0 ? "#F59E0B" : "#EF4444") : "#10B981";
          return (
            <li key={part.id} className="space-y-1">
              <div className="flex flex-wrap items-baseline gap-x-2 text-sm">
                <b>{part.item.nome}</b>
                <span className="text-xs text-muted-foreground">{qty(part.perKit)} {unitOf(part.item)}/kit · saldo {qty(part.stock)}</span>
                {bottleneck && <span className="text-xs font-bold uppercase tracking-wider" style={{ color }}>Gargalo</span>}
                <b className="ml-auto tabular-nums" style={{ color }}>{part.capacity}</b>
              </div>
              <div className="h-3 overflow-hidden rounded-full bg-muted">
                <motion.div className="h-full rounded-full" style={{ backgroundColor: color }}
                  initial={{ width: 0 }} animate={{ width: `${(part.capacity / max) * 100}%` }} transition={{ duration: 0.6, delay: n * 0.08 }} />
              </div>
            </li>
          );
        })}
      </ul>
    </Card>
  );
}

const PRESETS = [10, 30, 50, 100];

export function Planner({ parts }: { parts: Part[] }) {
  const [goal, setGoal] = useState("30");
  const target = Math.max(0, Math.floor(toNumber(goal)));
  const { lines, cost, partial } = shoppingFor(parts, target);

  const list = () => [
    `Lista de compra para ${target} kits`,
    ...lines.map((l) => [`- ${qty(l.missing)} ${unitOf(l.item)} de ${l.item.nome}`, l.unitCost > 0 && money(l.cost), l.item.linkRecompra].filter(Boolean).join(" · ")),
    `Total: ${money(cost)}${partial ? " (parcial: há peça sem custo)" : ""}`,
  ].join("\n");

  return (
    <Card className="space-y-4 p-5">
      <div>
        <h2 className="flex items-center gap-2 text-lg font-black"><Target className="size-5 text-primary" /> Simulador de campanha</h2>
        <p className="text-xs text-muted-foreground">Diga quantos kits quer entregar e saia com a lista de compra.</p>
      </div>
      <div className="flex flex-wrap items-center gap-2">
        <label className="flex items-center gap-2 text-sm font-semibold">
          Quero entregar
          <input className={cn(inputClass, "w-24 text-center text-lg font-black")} inputMode="numeric" value={goal} onChange={(e) => setGoal(e.target.value)} />
          kits
        </label>
        {PRESETS.map((n) => (
          <button key={n} type="button" aria-pressed={target === n} onClick={() => setGoal(String(n))}
            className={cn("cursor-pointer rounded-full border px-3 py-1 text-xs font-semibold",
              target === n ? "border-primary bg-primary/15" : "border-border text-muted-foreground hover:bg-muted")}>
            {n}
          </button>
        ))}
      </div>
      {lines.length === 0 ? (
        <p className="rounded-xl border border-emerald-500/40 bg-emerald-500/10 p-3 text-sm font-semibold">
          {target > 0 ? "O estoque atual já cobre essa campanha." : "Informe uma quantidade de kits."}
        </p>
      ) : (
        <>
          <ul className="space-y-1">
            {lines.map((l) => (
              <li key={l.id} className="flex items-center gap-2 border-t border-border pt-2 text-sm">
                <span className="min-w-0 flex-1 truncate">{l.item.nome}</span>
                <b className="tabular-nums">+{qty(l.missing)} {unitOf(l.item)}</b>
                <span className="w-24 text-right tabular-nums text-muted-foreground">{l.unitCost > 0 ? money(l.cost) : "sem preço"}</span>
                <button type="button" aria-label={`Abrir link de compra de ${l.item.nome}`} disabled={!l.item.linkRecompra}
                  className="cursor-pointer rounded-lg p-1 text-primary hover:bg-muted disabled:cursor-default disabled:opacity-20"
                  onClick={() => openLink(l.item.linkRecompra!)}>
                  <ExternalLink className="size-4" />
                </button>
              </li>
            ))}
          </ul>
          <div className="flex flex-wrap items-center justify-between gap-3">
            <p>
              <span className="text-xs text-muted-foreground">{partial ? "Total parcial" : "Total da campanha"}</span>
              <span className="block text-3xl font-black tabular-nums">{money(cost)}</span>
            </p>
            <Btn variant="ghost" onClick={() => void copy(list(), (m) => toast.success(m))}><Copy className="size-4" /> Copiar lista</Btn>
          </div>
        </>
      )}
    </Card>
  );
}
