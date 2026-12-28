"use client";

// Abertura: o tamanho do vazamento, o relógio, o retorno sobre a nossa mensalidade e a munição que falta.
import { Check, Droplets } from "lucide-react";
import { animate, motion, useReducedMotion } from "motion/react";
import { useEffect, useRef, useState, type ReactNode } from "react";
import { Card, Pill } from "@/components/imobgrowth/app/ui";
import { list, texts, type Obj } from "@/lib/gestao/mapping";
import { money } from "@/lib/gestao/tenants";
import { cn } from "@/lib/utils";
import { useUnit } from "../costs/useUnit";
import { AddButton, Kicker } from "../market/parts";
import { ACCOUNT, PAIN, PREMISES, QUESTIONS, STAKEHOLDER, decimal, lossOf, numbersOf, premisesOf, type Edit, type OnEdit } from "./model";

export function PainsHero({ niche, painMap, account, solution, opportunity, actions, onEdit }: {
  niche: string; painMap: Obj; account: Obj; solution: Obj; opportunity: Obj; actions: ReactNode; onEdit: OnEdit;
}) {
  const loss = lossOf(numbersOf(account));
  const shown = useCount(loss);
  const ammo = [
    { label: "Dores", done: list(painMap.pains).length > 0, edit: newPain(painMap) },
    { label: "Conta", done: loss > 0, edit: { title: "A conta", fields: ACCOUNT, value: account, save: (v: Obj) => ({ account: v }) } },
    { label: "Fontes", done: premisesOf(painMap.premises).length > 0, edit: { title: "De onde vem cada número", fields: PREMISES, value: painMap, save: (v: Obj) => ({ pain_map: v }) } },
    { label: "Perguntas", done: texts(solution.first_conversation_questions).length > 0, edit: { title: "Primeira conversa", fields: QUESTIONS, value: solution, save: (v: Obj) => ({ solution: v }) } },
    { label: "Decisor", done: list(opportunity.stakeholders).length > 0, edit: { title: "Quem decide", fields: STAKEHOLDER, value: {}, save: (v: Obj) => ({ opportunity: { ...opportunity, stakeholders: [v] } }) } },
  ];
  const missing = ammo.filter((a) => !a.done);

  return (
    <Card className="relative overflow-hidden border-red-500/30 bg-linear-to-br from-red-500/15 via-card to-card p-5 md:p-8">
      <motion.div aria-hidden className="pointer-events-none absolute -top-32 -right-20 size-96 rounded-full bg-red-500/25 blur-3xl"
        animate={{ opacity: [0.5, 1, 0.5] }} transition={{ duration: 3.5, repeat: Infinity }} />
      <div className="relative space-y-6">
        <div className="flex flex-wrap items-center justify-between gap-3">
          <div className="flex flex-wrap items-center gap-2">
            <Kicker className="text-red-500">O vazamento</Kicker>
            <Pill>{niche}</Pill>
          </div>
          <div className="flex flex-wrap gap-2">{actions}</div>
        </div>

        <div className="grid items-end gap-6 lg:grid-cols-[1fr_minmax(0,20rem)]">
          <div className="space-y-3">
            {loss > 0 ? (
              <>
                <p className="text-sm text-muted-foreground">Cada restaurante deste nicho deixa de ganhar</p>
                <p className="text-5xl font-black leading-none tracking-tighter tabular-nums text-red-500 md:text-7xl">
                  {money(shown)}<span className="ml-2 text-xl font-bold tracking-tight text-muted-foreground md:text-2xl">por mês</span>
                </p>
                <div className="flex flex-wrap gap-x-6 gap-y-1 text-sm">
                  <span><b className="tabular-nums">{money(loss * 12)}</b> <span className="text-muted-foreground">por ano</span></span>
                  <span><b className="tabular-nums">{money(loss / 30)}</b> <span className="text-muted-foreground">por dia</span></span>
                </div>
                <Bleeding monthly={loss} />
              </>
            ) : (
              <p className="max-w-xl text-2xl font-black leading-tight tracking-tight text-muted-foreground md:text-4xl">
                A conta ainda não foi feita. Sem número, a dor vira opinião.
              </p>
            )}
          </div>
          <Return loss={loss} />
        </div>

        <div className="space-y-2">
          <div className="flex items-baseline justify-between gap-3 text-xs">
            <span className="font-semibold text-muted-foreground">Munição para a conversa</span>
            <span className="font-black tabular-nums">{ammo.length - missing.length} de {ammo.length}</span>
          </div>
          <div className="grid grid-cols-5 gap-1">
            {ammo.map((a) => (
              <div key={a.label} className="space-y-1">
                <span aria-hidden className={cn("block h-2 rounded-full", a.done ? "bg-primary shadow-[0_0_8px] shadow-primary/60" : "bg-muted")} />
                <span className="flex items-center gap-1 text-[10px] font-semibold text-muted-foreground">
                  {a.done && <Check className="size-3 text-primary" />}{a.label}
                </span>
              </div>
            ))}
          </div>
          {!!missing.length && (
            <div className="flex flex-wrap items-center gap-2 pt-1">
              <span className="text-xs text-muted-foreground">Falta:</span>
              {missing.map((a) => <AddButton key={a.label} label={a.label} onClick={() => onEdit(a.edit)} />)}
            </div>
          )}
        </div>
      </div>
    </Card>
  );
}

export const newPain = (painMap: Obj): Edit => ({
  title: "Nova dor", fields: PAIN, value: {},
  save: (v) => ({ pain_map: { ...painMap, pains: [...list(painMap.pains), v] } }),
});

/** Número que sobe até o valor. */
function useCount(target: number) {
  const reduced = useReducedMotion();
  const [value, setValue] = useState(0);
  const from = useRef(0);
  useEffect(() => {
    if (reduced) return;
    const controls = animate(from.current, target, { duration: 1.2, ease: "easeOut", onUpdate: (v) => { from.current = v; setValue(v); } });
    return () => controls.stop();
  }, [target, reduced]);
  return reduced ? target : value;
}

/** Quanto escorreu desde que a tela abriu. */
function Bleeding({ monthly }: { monthly: number }) {
  const [seconds, setSeconds] = useState(0);
  useEffect(() => {
    const start = Date.now();
    const timer = setInterval(() => setSeconds((Date.now() - start) / 1000), 1000);
    return () => clearInterval(timer);
  }, []);
  const lost = (monthly / (30 * 24 * 3600)) * seconds;
  return (
    <p className="inline-flex items-center gap-2 rounded-full border border-red-500/30 bg-red-500/10 px-3 py-1.5 text-xs">
      <Droplets aria-hidden className="size-3.5 text-red-500" />
      <span>Desde que você abriu esta tela: <b className="tabular-nums text-red-500">
        {lost.toLocaleString("pt-BR", { style: "currency", currency: "BRL", minimumFractionDigits: 4 })}
      </b></span>
    </p>
  );
}

/** Perda dividida pela nossa mensalidade: o argumento de preço. */
function Return({ loss }: { loss: number }) {
  const { unit, missing } = useUnit();
  const ratio = unit && loss > 0 ? loss / unit.price : null;
  const weak = ratio !== null && ratio < 1;
  return (
    <div className={cn("rounded-2xl border p-4", weak ? "border-amber-500/40 bg-amber-500/10" : "border-primary/40 bg-primary/10")}>
      <Kicker className={weak ? "text-amber-500" : "text-primary"}>Contra o nosso preço</Kicker>
      {unit && ratio !== null ? (
        <>
          <p className="mt-1 text-4xl font-black tracking-tight tabular-nums">{decimal(ratio)}×</p>
          <p className="text-sm">
            Para cada R$ 1 que cobramos ({unit.planName}, {money(unit.price)}/mês), ele perde {money(ratio)}.
          </p>
          {weak && <p className="mt-2 text-xs font-semibold text-amber-500">A conta não sustenta o preço: revise os números ou o plano.</p>}
        </>
      ) : (
        <p className="mt-1 text-sm text-muted-foreground">{unit ? "Faça a conta para comparar." : missing}</p>
      )}
    </div>
  );
}
