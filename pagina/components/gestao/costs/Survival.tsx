"use client";

// Herói da tela: quantos clientes pagam a estrutura e quanto ela queima.
import { motion } from "motion/react";
import { Flag, Flame, Shield } from "lucide-react";
import type { ReactNode } from "react";
import { money } from "@/lib/gestao/tenants";
import { cn } from "@/lib/utils";
import { Card } from "@/components/imobgrowth/app/ui";
import { Chips } from "../parts";
import { breakEven, contribution, type Unit } from "./model";

/** Vagas desenhadas na trilha; acima disso cada vaga continua valendo 1 cliente e o resto é resumido. */
const MAX_SLOTS = 40;

export type Totals = { monthly: number; yearlyDirect: number; once: number; active: number };

export function Survival({ totals, unit, missing, paying, plans, planId, onPlan }: {
  totals: Totals; unit: Unit | null; missing: ReactNode; paying: number | null;
  plans: Record<string, string>; planId: string; onPlan: (id: string) => void;
}) {
  const need = unit ? breakEven(totals.monthly, unit) : null;
  const gap = need == null || paying == null ? null : need - paying;
  const slots = need == null ? 0 : Math.min(MAX_SLOTS, Math.max(need, paying ?? 0));

  return (
    <div className="grid gap-4 lg:grid-cols-[minmax(0,1fr)_18rem]">
      <Card className="relative overflow-hidden border-primary/40 bg-gradient-to-br from-primary/20 via-card to-card p-5 md:p-7">
        <div aria-hidden className="pointer-events-none absolute -right-24 -top-24 size-80 rounded-full bg-primary/20 blur-3xl" />
        <div className="relative space-y-5">
          <div className="flex flex-wrap items-center justify-between gap-2">
            <span className="flex items-center gap-2 text-xs font-bold uppercase tracking-[0.2em] text-primary">
              <Shield className="size-4" /> Placar de sobrevivência
            </span>
            {Object.keys(plans).length > 1 && <Chips options={plans} value={planId} onChange={onPlan} />}
          </div>

          {!unit ? (
            <div className="space-y-2 py-4">
              <p className="text-2xl font-black tracking-tight">Ainda não dá para saber quantos clientes pagam a conta.</p>
              <div className="text-sm text-muted-foreground">{missing}</div>
            </div>
          ) : need == null ? (
            <div className="space-y-2 py-4">
              <p className="text-2xl font-black tracking-tight text-red-500">Nenhuma quantidade de clientes paga a conta.</p>
              <p className="text-sm text-muted-foreground">
                Cada cliente paga {money(unit.price)} e custa {money(unit.variable)} por mês. Suba o preço ou corte o custo por cliente.
              </p>
            </div>
          ) : (
            <>
              <div className="flex flex-wrap items-end gap-x-5 gap-y-1">
                <motion.span key={need} initial={{ opacity: 0, y: 16 }} animate={{ opacity: 1, y: 0 }}
                  className="text-7xl font-black leading-none tabular-nums tracking-tighter md:text-8xl">
                  {need}
                </motion.span>
                <div className="pb-1">
                  <p className="text-xl font-black leading-tight md:text-2xl">{need === 1 ? "cliente paga" : "clientes pagam"} toda a sua estrutura</p>
                  <p className="text-sm text-muted-foreground">
                    Plano {unit.planName}: cada um deixa {money(contribution(unit))} por mês para os {money(totals.monthly)} fixos.
                  </p>
                </div>
              </div>

              <div className="space-y-2">
                <div className="flex flex-wrap items-center gap-1.5" role="img" aria-label={`${paying ?? 0} clientes pagantes de ${need} necessários`}>
                  {Array.from({ length: slots }, (_, i) => {
                    const on = i < (paying ?? 0);
                    return (
                      <motion.span key={i} initial={{ opacity: 0, scale: 0.6 }} animate={{ opacity: 1, scale: 1 }}
                        transition={{ delay: Math.min(i * 0.025, 0.6) }} className="flex items-center gap-1.5">
                        <span className={cn(
                          "block h-8 w-4 rounded-md border",
                          on ? "border-emerald-400 bg-emerald-500 shadow-lg shadow-emerald-500/40" : "border-dashed border-muted-foreground/50",
                        )} />
                        {i === need - 1 && <Flag aria-hidden className="size-5 text-primary" />}
                      </motion.span>
                    );
                  })}
                  {Math.max(need, paying ?? 0) > slots && <span className="text-xs text-muted-foreground">+{Math.max(need, paying ?? 0) - slots}</span>}
                </div>
                <p className={cn("text-sm font-semibold", gap != null && gap <= 0 ? "text-emerald-500" : "text-amber-500")}>
                  {gap == null ? "Lendo os clientes pagantes…"
                    : need === 0 ? "Sem custo fixo: cada cliente já dá lucro."
                    : gap > 0 ? `Você tem ${paying}. ${gap === 1 ? "Falta 1 cliente" : `Faltam ${gap} clientes`} para a estrutura sair de graça.`
                    : `Você tem ${paying}. A estrutura está paga; daqui para cima é lucro.`}
                </p>
              </div>
            </>
          )}
        </div>
      </Card>

      <Card className="flex flex-col justify-center gap-4 p-5">
        <span className="flex items-center gap-2 text-xs font-bold uppercase tracking-[0.2em] text-muted-foreground">
          <Flame className="size-4 text-orange-500" /> Queima
        </span>
        <div>
          <div className="text-4xl font-black tabular-nums">{money(totals.monthly)}</div>
          <div className="text-xs text-muted-foreground">por mês · anuais entram divididos por 12</div>
        </div>
        <dl className="space-y-2 border-t border-border pt-3 text-sm">
          {([
            ["Por dia", money((totals.monthly * 12) / 365)],
            ["Em 12 meses", money(totals.monthly * 12)],
            ["Cobrança anual", money(totals.yearlyDirect)],
            ["Setup / únicos", money(totals.once)],
            ["Custos ativos", String(totals.active)],
          ] as const).map(([label, value]) => (
            <div key={label} className="flex justify-between gap-2">
              <dt className="text-muted-foreground">{label}</dt>
              <dd className="font-bold tabular-nums">{value}</dd>
            </div>
          ))}
        </dl>
      </Card>
    </div>
  );
}
