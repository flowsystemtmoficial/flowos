"use client";

// Máquina de retorno: com N clientes, em quantos meses o capital volta.
import { motion } from "motion/react";
import { Check, Rocket } from "lucide-react";
import { useState, type ReactNode } from "react";
import { money } from "@/lib/gestao/tenants";
import { cn } from "@/lib/utils";
import { Card } from "@/components/imobgrowth/app/ui";
import { Chips } from "../parts";
import { breakEven, contribution, type Unit } from "../costs/model";
import { monthsLabel, payback } from "./model";

const HORIZON = 12;

export function Payback({ capital, unit, fixed, missing, paying, plans, planId, onPlan }: {
  capital: number; unit: Unit | null; fixed: number | null; missing: ReactNode; paying: number | null;
  plans: Record<string, string>; planId: string; onPlan: (id: string) => void;
}) {
  // Enquanto ninguém mexe no controle, acompanha os clientes pagantes reais.
  const [picked, setPicked] = useState<number | null>(null);
  const clients = picked ?? paying ?? 0;

  if (!unit || fixed == null) {
    return (
      <Card className="space-y-2 p-5">
        <h2 className="text-lg font-black">Máquina de retorno</h2>
        <p className="text-sm text-muted-foreground">{unit ? "Carregando os custos fixos…" : missing}</p>
      </Card>
    );
  }

  const even = breakEven(fixed, unit);
  const { profit, months } = payback(capital, fixed, clients, unit);
  const max = Math.min(500, Math.max(30, (even ?? 0) * 3, clients * 2));
  const recovered = (month: number) => (capital > 0 && profit > 0 ? Math.min(1, (profit * month) / capital) : 0);

  const milestones = [
    ["Primeiro cliente", clients >= 1],
    [even == null ? "Estrutura paga" : `Estrutura paga (${even} ${even === 1 ? "cliente" : "clientes"})`, even != null && clients >= even],
    [`Capital de volta em ${HORIZON} meses`, capital > 0 && months != null && months <= HORIZON],
  ] as const;

  return (
    <Card className="space-y-5 p-5">
      <div className="flex flex-wrap items-start justify-between gap-2">
        <div>
          <h2 className="flex items-center gap-2 text-lg font-black"><Rocket className="size-5 text-primary" /> Máquina de retorno</h2>
          <p className="text-xs text-muted-foreground">
            Cada cliente do plano {unit.planName} deixa {money(contribution(unit))} por mês. Fixos: {money(fixed)}. O setup cobrado fica fora da conta.
          </p>
        </div>
        {Object.keys(plans).length > 1 && <Chips options={plans} value={planId} onChange={onPlan} />}
      </div>

      <div className="grid items-end gap-4 md:grid-cols-2">
        <div className="space-y-2">
          <p className="text-sm font-semibold text-muted-foreground">
            E se eu tiver <b className="text-3xl font-black tabular-nums text-primary">{clients}</b> {clients === 1 ? "cliente" : "clientes"}?
          </p>
          <input type="range" min={0} max={max} value={clients} onChange={(e) => setPicked(Number(e.target.value))}
            className="w-full cursor-pointer accent-primary" aria-label="Quantidade de clientes" />
          {paying != null && picked != null && picked !== paying && (
            <button type="button" className="cursor-pointer text-xs font-semibold text-primary" onClick={() => setPicked(null)}>
              Voltar para os {paying} atuais
            </button>
          )}
        </div>
        <div className="md:text-right">
          {months == null ? (
            <>
              <p className="text-2xl font-black tracking-tight text-amber-500">Ainda não começou a voltar.</p>
              <p className="text-sm text-muted-foreground">
                {even == null ? "O cliente custa mais do que paga. Ajuste preço ou custo."
                  : `Sobra lucro a partir de ${Math.floor(fixed / contribution(unit)) + 1} clientes.`}
              </p>
            </>
          ) : (
            <>
              <p className="text-3xl font-black tracking-tight text-emerald-500 md:text-4xl">
                {capital > 0 ? monthsLabel(months) : "Nada a recuperar"}
              </p>
              <p className="text-sm text-muted-foreground">
                {capital > 0 ? "para o capital voltar, " : ""}com {money(profit)} de lucro por mês.
              </p>
            </>
          )}
        </div>
      </div>

      <div className="space-y-1">
        <div className="flex h-24 items-end gap-1" role="img"
          aria-label={`Em ${HORIZON} meses, ${Math.round(recovered(HORIZON) * 100)}% do capital recuperado`}>
          {Array.from({ length: HORIZON }, (_, i) => {
            const part = recovered(i + 1);
            return (
              <div key={i} title={`Mês ${i + 1}: ${Math.round(part * 100)}% recuperado`} className="flex h-full flex-1 items-end overflow-hidden rounded-md bg-muted">
                <motion.div className={cn("w-full", part >= 1 ? "bg-emerald-500" : "bg-primary/60")}
                  initial={{ height: 0 }} animate={{ height: `${part * 100}%` }} transition={{ delay: i * 0.03 }} />
              </div>
            );
          })}
        </div>
        <div className="flex justify-between text-xs text-muted-foreground"><span>Mês 1</span><span>Mês {HORIZON}</span></div>
      </div>

      <div className="grid gap-2 sm:grid-cols-3">
        {milestones.map(([label, done]) => (
          <div key={label} className={cn("flex items-center gap-2 rounded-xl border p-3 text-sm font-semibold",
            done ? "border-emerald-500/50 bg-emerald-500/10" : "border-dashed border-border text-muted-foreground")}>
            <span className={cn("flex size-5 shrink-0 items-center justify-center rounded-full border", done ? "border-emerald-500 bg-emerald-500 text-white" : "border-muted-foreground/50")}>
              {done && <Check className="size-3" />}
            </span>
            {label}
          </div>
        ))}
      </div>
    </Card>
  );
}
