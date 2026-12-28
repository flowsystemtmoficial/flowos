"use client";

// Ato 4: como estancamos — implantação em linha do tempo e o que se entrega todo mês.
import { Repeat } from "lucide-react";
import { motion } from "motion/react";
import { Btn, Card } from "@/components/imobgrowth/app/ui";
import type { Obj } from "@/lib/gestao/mapping";
import { Act, Kicker } from "../market/parts";
import { PLAN, items, type OnEdit } from "./model";

export function Plan({ account, onEdit }: { account: Obj; onEdit: OnEdit }) {
  const setup = items(account.implementation_description);
  const monthly = items(account.recurrence_description);
  return (
    <Act id="estancar" step={4} title="Como estancamos" question="O que entregamos para o vazamento parar?"
      action={<Btn variant="ghost" onClick={() => onEdit({ title: "Como estancamos", fields: PLAN, value: account, save: (v) => ({ account: v }) })}>Editar</Btn>}>
      <div className="grid gap-3 lg:grid-cols-2 lg:items-start">
        <Card className="space-y-4 p-5">
          <Kicker className="text-primary">Implantação</Kicker>
          {!setup.length && <p className="text-sm text-muted-foreground">Nada preenchido.</p>}
          <ol>
            {setup.map((t, i) => (
              <motion.li key={i} initial={{ opacity: 0, x: -8 }} whileInView={{ opacity: 1, x: 0 }} viewport={{ once: true }} transition={{ delay: i * 0.05 }}
                className="relative flex gap-3 pb-4 text-sm last:pb-0">
                {i < setup.length - 1 && <span aria-hidden className="absolute top-6 bottom-0 left-3 w-px bg-primary/30" />}
                <span className="flex size-6 shrink-0 items-center justify-center rounded-full bg-primary text-xs font-black text-primary-foreground">{i + 1}</span>
                <span className="min-w-0 break-words">{t}</span>
              </motion.li>
            ))}
          </ol>
        </Card>
        <Card className="space-y-4 p-5">
          <Kicker className="flex items-center gap-2 text-emerald-500"><Repeat aria-hidden className="size-3.5" /> Todo mês</Kicker>
          {!monthly.length && <p className="text-sm text-muted-foreground">Nada preenchido.</p>}
          <ul className="space-y-2">
            {monthly.map((t, i) => (
              <li key={i} className="rounded-xl border border-emerald-500/30 bg-emerald-500/5 p-3 text-sm break-words">{t}</li>
            ))}
          </ul>
        </Card>
      </div>
    </Act>
  );
}
