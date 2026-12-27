"use client";

// Cofre de 2027: quanto do teto as vagas consomem e quantos clientes sustentam o plano.
import { Pencil, Target, Vault as VaultIcon } from "lucide-react";
import { motion } from "motion/react";
import type { ReactNode } from "react";
import { money } from "@/lib/gestao/tenants";
import { cn } from "@/lib/utils";
import { Btn, Card } from "@/components/imobgrowth/app/ui";
import { breakEven, type Unit } from "../costs/model";

export function Vault({ budget, hiring, notes, salaries, percent, fixed, unit, missing, paying, onEdit }: {
  budget: number; hiring: number; notes: string; salaries: number; percent: number; fixed: number | null;
  unit: Unit | null; missing: ReactNode; paying: number | null; onEdit: () => void;
}) {
  const over = budget > 0 && hiring > budget;
  const used = budget > 0 ? Math.min(100, (hiring / budget) * 100) : 0;
  // O percentual do MRR sai de cada mensalidade, então entra no custo por cliente, não no fixo.
  const need = unit && fixed != null
    ? breakEven(fixed + salaries, { ...unit, variable: unit.variable + (unit.price * percent) / 100 })
    : null;

  return (
    <div className="grid gap-4 lg:grid-cols-[minmax(0,1fr)_22rem]">
      <Card className="space-y-4 p-5">
        <div className="flex items-center justify-between gap-3">
          <span className="flex items-center gap-2 text-xs font-bold uppercase tracking-[0.2em] text-muted-foreground">
            <VaultIcon className="size-4 text-primary" /> Cofre de 2027 · empresa toda
          </span>
          <Btn variant="ghost" onClick={onEdit}><Pencil className="size-4" /> {budget ? "Editar" : "Definir"}</Btn>
        </div>
        <p className="text-3xl font-black tabular-nums tracking-tight">
          {money(hiring)}<span className="text-base font-semibold text-muted-foreground"> em vagas{budget > 0 && ` de ${money(budget)}/mês`}</span>
        </p>
        <div className="h-4 overflow-hidden rounded-full bg-muted">
          <motion.div className={cn("h-full rounded-full", over ? "bg-red-500" : "bg-emerald-500")}
            initial={{ width: 0 }} animate={{ width: `${used}%` }} transition={{ duration: 0.6 }} />
        </div>
        <p className={cn("text-sm font-semibold", !budget ? "text-muted-foreground" : over ? "text-red-500" : "text-emerald-500")}>
          {!budget ? "Sem teto definido." : over ? `Estourou ${money(hiring - budget)}/mês.` : `Sobram ${money(budget - hiring)}/mês.`}
        </p>
        {notes && <p className="whitespace-pre-wrap text-sm">{notes}</p>}
      </Card>

      <Card className="flex flex-col justify-center gap-3 p-5">
        <span className="flex items-center gap-2 text-xs font-bold uppercase tracking-[0.2em] text-muted-foreground">
          <Target className="size-4 text-emerald-500" /> Meta de sustento
        </span>
        {need == null ? (
          <p className="text-sm text-muted-foreground">
            {fixed == null ? "Carregando custos…" : unit ? "Cada cliente não deixa sobra: nenhum número de clientes paga o time." : missing}
          </p>
        ) : (
          <>
            <div className="flex items-end gap-3">
              <span className="text-6xl font-black leading-none tabular-nums">{need}</span>
              <span className="pb-1 text-sm font-semibold">{need === 1 ? "cliente" : "clientes"}</span>
            </div>
            <p className="text-sm text-muted-foreground">pagam os custos fixos, o time de hoje e as vagas abertas.</p>
            {paying != null && (
              <p className={cn("text-sm font-semibold", paying >= need ? "text-emerald-500" : "text-amber-500")}>
                {paying >= need ? `Você tem ${paying}: a conta fecha.` : `Você tem ${paying}. ${need - paying === 1 ? "Falta 1" : `Faltam ${need - paying}`}.`}
              </p>
            )}
          </>
        )}
      </Card>
    </div>
  );
}
