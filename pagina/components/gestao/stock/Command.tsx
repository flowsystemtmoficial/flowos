"use client";

// Herói da tela: quantos kits dá para entregar, o que trava e qual a próxima compra.
import { motion } from "motion/react";
import { AlertTriangle, Factory, Zap } from "lucide-react";
import { money } from "@/lib/gestao/tenants";
import { Btn, Card } from "@/components/imobgrowth/app/ui";
import { monthsLabel, qty, type Item } from "../investments/model";
import { unitOf, type Part, type nextMove } from "./model";

export function Command({ parts, kits, kitCost, stockValue, critical, pace, move, onRestock, onNew }: {
  parts: Part[]; kits: number; kitCost: number; stockValue: number; critical: number;
  pace: { perMonth: number; months: number } | null; move: ReturnType<typeof nextMove>;
  onRestock: (item: Item, quantity: number) => void; onNew: () => void;
}) {
  const bottlenecks = parts.filter((p) => p.capacity === kits);
  const tone = kits > 0 ? "#10B981" : "#EF4444";
  const stats = [
    ["Custo por kit", money(kitCost)],
    ["Capital parado", money(stockValue)],
    ["Alertas", String(critical)],
  ];

  return (
    <div className="grid gap-4 lg:grid-cols-[minmax(0,1fr)_22rem]">
      <Card className="relative overflow-hidden border-primary/40 bg-gradient-to-br from-primary/20 via-card to-card p-5 md:p-7">
        <div aria-hidden className="pointer-events-none absolute -right-24 -top-24 size-80 rounded-full bg-primary/20 blur-3xl" />
        <div className="relative space-y-5">
          <span className="flex items-center gap-2 text-xs font-bold uppercase tracking-[0.2em] text-primary">
            <Factory className="size-4" /> Poder de entrega
          </span>
          <div>
            <div className="flex items-end gap-3">
              <motion.span key={kits} initial={{ opacity: 0, y: 16 }} animate={{ opacity: 1, y: 0 }}
                className="text-7xl font-black leading-none tabular-nums tracking-tighter md:text-8xl" style={{ color: tone }}>
                {kits}
              </motion.span>
              <span className="pb-2 text-lg font-bold">{kits === 1 ? "kit pronto" : "kits prontos"}</span>
            </div>
            <p className="mt-2 text-sm text-muted-foreground">
              {parts.length === 0 ? "Nenhuma peça de kit definida: informe quantas unidades de cada insumo vão em um kit."
                : `Gargalo: ${bottlenecks.map((p) => p.item.nome).join(", ")}${pace ? ` · autonomia de ${monthsLabel(pace.months)} (${qty(pace.perMonth)} kits/mês)` : ""}`}
            </p>
          </div>
          <dl className="grid grid-cols-3 gap-2">
            {stats.map(([label, value]) => (
              <div key={label} className="rounded-xl border border-border bg-background/50 p-3">
                <dt className="text-xs text-muted-foreground">{label}</dt>
                <dd className="text-lg font-black tabular-nums" style={label === "Alertas" && critical ? { color: "#EF4444" } : undefined}>{value}</dd>
              </div>
            ))}
          </dl>
        </div>
      </Card>

      <Card className="flex flex-col gap-3 p-5">
        <span className="flex items-center gap-2 text-xs font-bold uppercase tracking-[0.2em] text-muted-foreground">
          <Zap className="size-4 text-amber-500" /> Próxima jogada
        </span>
        {!move ? (
          <>
            <p className="text-sm text-muted-foreground">Cadastre as peças do kit para a tela apontar o que comprar.</p>
            <Btn onClick={onNew}>Cadastrar peça</Btn>
          </>
        ) : (
          <>
            <div className="flex items-end gap-2">
              <span className="text-4xl font-black leading-none tabular-nums text-muted-foreground">{move.kits}</span>
              <span className="pb-1 text-muted-foreground">→</span>
              <span className="text-5xl font-black leading-none tabular-nums text-emerald-500">{move.target}</span>
              <span className="pb-1 text-sm font-semibold">kits</span>
            </div>
            <ul className="space-y-2">
              {move.lines.map((line) => (
                <li key={line.id} className="flex items-center gap-2 text-sm">
                  <span className="min-w-0 flex-1">
                    Compre <b className="tabular-nums">{qty(line.missing)} {unitOf(line.item)}</b> de {line.item.nome}
                  </span>
                  <Btn variant="ghost" className="px-2.5 py-1 text-xs" onClick={() => onRestock(line.item, line.missing)}>Repor</Btn>
                </li>
              ))}
            </ul>
            <p className="mt-auto text-sm">
              Investimento: <b className="tabular-nums">{money(move.cost)}</b>
              {move.partial && (
                <span className="ml-2 inline-flex items-center gap-1 text-xs text-amber-500"><AlertTriangle className="size-3.5" /> há peça sem custo</span>
              )}
            </p>
          </>
        )}
      </Card>
    </div>
  );
}
