"use client";

// Herói da tela: quanto dinheiro está em campo e o que é preciso para ele voltar.
import { motion } from "motion/react";
import { Landmark, Target } from "lucide-react";
import { money } from "@/lib/gestao/tenants";
import { Card } from "@/components/imobgrowth/app/ui";
import type { Unit } from "../costs/model";
import { KINDS, ageLabel, clientsFor, dayOf, kindOf, spentOn, type Investment } from "./model";

export function Vault({ total, list, unit, fixed, paying }: {
  total: number; list: Investment[]; unit: Unit | null; fixed: number | null; paying: number | null;
}) {
  const purchases = list.filter((i) => kindOf(i) !== "baixa");
  // A lista já vem da mais recente para a mais antiga.
  const last = purchases.length ? ageLabel(dayOf(purchases[0])) : "";
  const split = (["investimento", "compra"] as const).map((kind) => ({ ...KINDS[kind], kind, value: spentOn(list, kind) }));
  const sum = split.reduce((s, part) => s + part.value, 0);
  const need = unit && fixed != null && total > 0 ? clientsFor(total, fixed, 12, unit) : null;

  return (
    <div className="grid gap-4 lg:grid-cols-[minmax(0,1fr)_20rem]">
      <Card className="relative overflow-hidden border-primary/40 bg-gradient-to-br from-primary/20 via-card to-card p-5 md:p-7">
        <div aria-hidden className="pointer-events-none absolute -right-24 -top-24 size-80 rounded-full bg-primary/20 blur-3xl" />
        <div className="relative space-y-5">
          <span className="flex items-center gap-2 text-xs font-bold uppercase tracking-[0.2em] text-primary">
            <Landmark className="size-4" /> Capital em campo
          </span>
          <div>
            <motion.div key={total} initial={{ opacity: 0, y: 16 }} animate={{ opacity: 1, y: 0 }}
              className="text-5xl font-black leading-none tabular-nums tracking-tighter md:text-7xl">
              {money(total)}
            </motion.div>
            <p className="mt-2 text-sm text-muted-foreground">
              {purchases.length === 0 ? "Nenhuma compra lançada ainda."
                : `${purchases.length} ${purchases.length === 1 ? "compra" : "compras"}${last && ` · última ${last}`}`}
            </p>
          </div>
          {sum > 0 && (
            <div className="space-y-2">
              <div className="flex h-4 gap-0.5 overflow-hidden rounded-full bg-muted">
                {split.map((part) => (
                  <motion.div key={part.kind} style={{ backgroundColor: part.color }}
                    initial={{ width: 0 }} animate={{ width: `${(part.value / sum) * 100}%` }} transition={{ duration: 0.6 }} />
                ))}
              </div>
              <div className="flex flex-wrap gap-x-5 gap-y-1 text-xs">
                {split.map((part) => (
                  <span key={part.kind} className="flex items-center gap-1.5">
                    <span className="size-2 rounded-full" style={{ backgroundColor: part.color }} />
                    {part.label} <b className="tabular-nums">{money(part.value)}</b>
                  </span>
                ))}
              </div>
            </div>
          )}
        </div>
      </Card>

      <Card className="flex flex-col justify-center gap-3 p-5">
        <span className="flex items-center gap-2 text-xs font-bold uppercase tracking-[0.2em] text-muted-foreground">
          <Target className="size-4 text-emerald-500" /> Meta de recuperação
        </span>
        {need == null ? (
          <p className="text-sm text-muted-foreground">
            {total <= 0 ? "Sem capital a recuperar."
              : unit && fixed != null ? "Cada cliente não deixa sobra: nenhum número de clientes devolve o capital."
              : "A meta aparece quando houver preço, nicho e custos."}
          </p>
        ) : (
          <>
            <div className="flex items-end gap-3">
              <span className="text-6xl font-black leading-none tabular-nums">{need}</span>
              <span className="pb-1 text-sm font-semibold">{need === 1 ? "cliente" : "clientes"} por 12 meses</span>
            </div>
            <p className="text-sm text-muted-foreground">pagam os custos fixos e devolvem tudo o que você investiu.</p>
            {paying != null && (
              <p className={paying >= need ? "text-sm font-semibold text-emerald-500" : "text-sm font-semibold text-amber-500"}>
                {paying >= need ? `Você tem ${paying}: no ritmo certo.` : `Você tem ${paying}. ${need - paying === 1 ? "Falta 1" : `Faltam ${need - paying}`}.`}
              </p>
            )}
          </>
        )}
      </Card>
    </div>
  );
}
