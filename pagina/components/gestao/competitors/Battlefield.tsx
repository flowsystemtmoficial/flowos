"use client";

// Mapa do campo: preço de entrada contra arsenal. Quem não tem os dois fica na faixa de fora.
import { motion } from "motion/react";
import { money } from "@/lib/gestao/tenants";
import { cn } from "@/lib/utils";
import { Card } from "@/components/imobgrowth/app/ui";
import { P } from "@/lib/gestao/product";
import { useUnit } from "../costs/useUnit";
import { LEVELS, percent, type Rival } from "./model";

export function Battlefield({ rivals, ours, onOpen }: { rivals: Rival[]; ours: number | null; onOpen: (name: string) => void }) {
  const { unit } = useUnit();
  const price = unit?.price ?? 0;
  const placed = rivals.flatMap((r) => (r.price !== null && r.arsenal !== null ? [{ ...r, price: r.price, arsenal: r.arsenal }] : []))
    .sort((a, b) => a.price - b.price);
  const outside = rivals.filter((r) => r.price === null || r.arsenal === null);

  const sorted = placed.map((r) => r.price);
  const median = sorted.length ? (sorted[Math.floor((sorted.length - 1) / 2)] + sorted[Math.ceil((sorted.length - 1) / 2)]) / 2 : 0;
  const max = Math.max(1, price, ...sorted) * 1.15;
  // Margem de 6% para os pontos das bordas não serem cortados.
  const x = (v: number) => 6 + (v / max) * 88;
  const y = (v: number) => 6 + v * 88;
  const split = median ? x(median) : 50;

  return (
    <Card className="space-y-3">
      <div>
        <h2 className="font-bold">Mapa do campo</h2>
        <p className="text-xs text-muted-foreground">
          Para a direita, mais caro. Para cima, mais arsenal. A linha vertical é o preço mediano dos rivais.
        </p>
      </div>

      {placed.length ? (
        <div className="relative h-96 overflow-hidden rounded-xl border border-border bg-muted/20">
          <span aria-hidden className="absolute inset-y-0 w-px border-l border-dashed border-border" style={{ left: `${split}%` }} />
          <span aria-hidden className="absolute inset-x-0 border-t border-dashed border-border" style={{ bottom: `${y(0.5)}%` }} />
          <Corner className="left-3 top-2" title="Guerra de preço" text="barato e completo" />
          <Corner className="right-3 top-2 text-right" title="Fortaleza" text="caro e completo" />
          <Corner className="bottom-2 left-3" title="Presa fácil" text="barato e incompleto" />
          <Corner className="bottom-2 right-3 text-right" title="Nicho caro" text="caro e incompleto" />

          {placed.map((r, i) => (
            <motion.button key={r.name} type="button" onClick={() => onOpen(r.name)}
              initial={{ opacity: 0, scale: 0 }} animate={{ opacity: 1, scale: 1 }} transition={{ delay: i * 0.05 }}
              title={`${r.name}: a partir de ${money(r.price)}, arsenal ${percent(r.arsenal)}`}
              className="absolute z-10 -ml-4 -mb-4 flex size-8 cursor-pointer items-center justify-center rounded-full border-2 bg-card text-xs font-black hover:z-30"
              style={{ left: `${x(r.price)}%`, bottom: `${y(r.arsenal)}%`, borderColor: LEVELS[r.level!].color }}>
              {r.name.charAt(0).toUpperCase()}
              <span className={cn("pointer-events-none absolute left-1/2 max-w-28 -translate-x-1/2 truncate whitespace-nowrap text-[10px] font-semibold", i % 2 ? "bottom-full mb-0.5" : "top-full mt-0.5")}>
                {r.name}
              </span>
            </motion.button>
          ))}

          {price > 0 && ours !== null && (
            <span className="absolute z-20 -ml-3.5 -mb-3.5 size-7" style={{ left: `${x(price)}%`, bottom: `${y(ours)}%` }}
              title={`${P.name}: ${money(price)}, arsenal ${percent(ours)}`}>
              <span aria-hidden className="absolute inset-0 rotate-45 rounded-md border-2 border-background bg-primary shadow-[0_0_24px_var(--primary)]" />
              <span className="absolute left-1/2 top-full mt-1 -translate-x-1/2 whitespace-nowrap text-[11px] font-black text-primary">Nós</span>
            </span>
          )}
        </div>
      ) : (
        <p className="rounded-xl border border-dashed border-border p-6 text-center text-sm text-muted-foreground">
          Para entrar no mapa, o rival precisa de um plano com preço mensal e pelo menos um terço das funcionalidades marcadas.
        </p>
      )}

      {placed.length > 0 && (price <= 0 || ours === null) && (
        <p className="text-xs text-amber-500">
          {ours === null ? "Calibre o nosso arsenal para aparecermos no mapa." : "Publique um plano com mensalidade para aparecermos no mapa."}
        </p>
      )}

      {!!outside.length && (
        <div className="flex flex-wrap items-center gap-2 text-xs">
          <span className="font-bold uppercase tracking-wider text-muted-foreground">Fora do mapa</span>
          {outside.map((r) => (
            <button key={r.name} type="button" onClick={() => onOpen(r.name)}
              className="cursor-pointer rounded-full border border-dashed border-border px-3 py-1 hover:border-primary">
              <b>{r.name}</b> <span className="text-muted-foreground">{r.price === null ? "preço oculto" : "pouca informação"}</span>
            </button>
          ))}
        </div>
      )}
    </Card>
  );
}

const Corner = ({ title, text, className }: { title: string; text: string; className: string }) => (
  <div aria-hidden className={cn("pointer-events-none absolute", className)}>
    <div className="text-xs font-black uppercase tracking-wider text-muted-foreground/70">{title}</div>
    <div className="text-[10px] text-muted-foreground/60">{text}</div>
  </div>
);
