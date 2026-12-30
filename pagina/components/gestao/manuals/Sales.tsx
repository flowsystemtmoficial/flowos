"use client";

// Vender: a conversa em linha do tempo, o duelo de objeções, a linha vermelha e a conta do ganho.
import { Ban, Calculator, ChevronDown, Play, Swords } from "lucide-react";
import { AnimatePresence, motion } from "motion/react";
import { useState } from "react";
import { Btn, Card, Field, inputClass } from "@/components/imobgrowth/app/ui";
import { toNumber } from "@/lib/gestao/business";
import { P, type ProductId } from "@/lib/gestao/product";
import { money } from "@/lib/gestao/tenants";
import { cn } from "@/lib/utils";
import { useUnit } from "../costs/useUnit";
import { EditButton, Kicker } from "../market/parts";
import { FieldMode } from "./FieldMode";
import { isObjection, isRedLine, objectionSaid, sentences } from "./model";
import { Speech, focusRing, itemId, type ToolProps } from "./parts";

export function Sales({ lines, focus, onEdit }: ToolProps) {
  const [live, setLive] = useState(false);
  const [open, setOpen] = useState<number | null>(focus);
  const objections = lines.filter(isObjection);
  const redLines = lines.filter(isRedLine);
  const steps = lines.filter((l) => !isObjection(l) && !isRedLine(l));

  return (
    <div className="space-y-4">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <p className="text-sm text-muted-foreground">A conversa do começo ao fim. Toque na fala para copiar.</p>
        <Btn onClick={() => setLive(true)}><Play className="size-4" /> Modo Conversa</Btn>
      </div>

      <div className="grid items-start gap-4 lg:grid-cols-[minmax(0,1fr)_22rem]">
        <ol className="relative space-y-3 before:absolute before:top-4 before:bottom-4 before:left-4 before:w-px before:bg-linear-to-b before:from-primary before:to-primary/10">
          {steps.map((l, i) => (
            <motion.li key={l.index} id={itemId(l.index)} className="relative pl-12"
              initial={{ opacity: 0, y: 12 }} whileInView={{ opacity: 1, y: 0 }} viewport={{ once: true }}>
              <span aria-hidden className="absolute top-3 left-0 flex size-8 items-center justify-center rounded-full border border-primary/50 bg-card text-xs font-black tabular-nums text-primary shadow-[0_0_12px] shadow-primary/30">{i + 1}</span>
              <Card className={cn("space-y-2", focusRing(focus === l.index))}>
                <div className="flex items-start justify-between gap-2">
                  <h3 className="font-black tracking-tight">{l.title || `Passo ${i + 1}`}</h3>
                  <EditButton label="Editar passo" onClick={() => onEdit(l)} />
                </div>
                <Speech body={l.body} />
              </Card>
            </motion.li>
          ))}
        </ol>

        <div className="space-y-4">
          {!!redLines.length && (
            <Card className="space-y-3 border-red-500/40 bg-linear-to-br from-red-500/15 to-card">
              <Kicker className="flex items-center gap-1.5 text-red-500"><Ban className="size-3.5" /> Linha vermelha</Kicker>
              {redLines.map((l) => (
                <div key={l.index} id={itemId(l.index)} className={cn("space-y-2 rounded-lg", focusRing(focus === l.index))}>
                  <div className="flex items-start justify-between gap-2">
                    <p className="font-black">{l.title}</p>
                    <EditButton label="Editar limite" onClick={() => onEdit(l)} />
                  </div>
                  {sentences(l.body).map((s, i) => <Speech key={i} body={s} />)}
                </div>
              ))}
            </Card>
          )}

          {!!objections.length && (
            <Card className="space-y-2">
              <Kicker className="flex items-center gap-1.5 text-amber-500"><Swords className="size-3.5" /> Duelo de objeções</Kicker>
              <p className="text-xs text-muted-foreground">Ouça o que ele diz, tente responder e só então abra.</p>
              {objections.map((l) => {
                const shown = open === l.index;
                return (
                  <div key={l.index} id={itemId(l.index)} className={cn("rounded-xl border border-amber-500/30", focusRing(focus === l.index))}>
                    <button type="button" aria-expanded={shown} onClick={() => setOpen(shown ? null : l.index)}
                      className="flex w-full cursor-pointer items-center justify-between gap-2 p-3 text-left text-sm font-bold">
                      {objectionSaid(l)}
                      <ChevronDown className={cn("size-4 shrink-0 text-amber-500 transition-transform", shown && "rotate-180")} />
                    </button>
                    <AnimatePresence initial={false}>
                      {shown && (
                        <motion.div initial={{ height: 0, opacity: 0 }} animate={{ height: "auto", opacity: 1 }} exit={{ height: 0, opacity: 0 }} className="overflow-hidden">
                          <div className="space-y-2 border-t border-amber-500/20 p-3">
                            <div className="flex items-center justify-between">
                              <Kicker className="text-primary">Você responde</Kicker>
                              <EditButton label="Editar objeção" onClick={() => onEdit(l)} />
                            </div>
                            <Speech body={l.body} />
                          </div>
                        </motion.div>
                      )}
                    </AnimatePresence>
                  </div>
                );
              })}
            </Card>
          )}

          <GainCalculator />
        </div>
      </div>

      {live && !!lines.length && <FieldMode lines={lines} onClose={() => setLive(false)} />}
    </div>
  );
}

const CALCS: Record<ProductId, { count: string; value: string; unit: string; start: string[] }> = {
  imobgrowth: { count: "Negócios perdidos no mês", value: "Comissão média (R$)", unit: "negócios a mais por mês", start: ["1", "8000", "100"] },
  chefgrowth: { count: "Pedidos perdidos no mês", value: "Ticket médio (R$)", unit: "pedidos a mais por mês", start: ["14", "60", "40"] },
  fightgrowth: { count: "Alunos perdidos no mês", value: "Mensalidade média (R$)", unit: "alunos retidos por mês", start: ["6", "150", "60"] },
};
const CALC = CALCS[P.id];

/** A conta feita na frente do cliente, com os números dele. Nada é salvo. */
function GainCalculator() {
  const { unit, missing } = useUnit();
  const [[count, value, margin], setNumbers] = useState(CALC.start);
  const perSale = (toNumber(value) * toNumber(margin)) / 100;
  const gain = toNumber(count) * perSale;
  const even = unit && perSale > 0 ? Math.ceil(unit.price / perSale) : null;
  const fields: [string, string][] = [[CALC.count, count], [CALC.value, value], ["Margem (%)", margin]];

  return (
    <Card className="space-y-3 border-primary/40 bg-linear-to-br from-primary/15 to-card">
      <Kicker className="flex items-center gap-1.5 text-primary"><Calculator className="size-3.5" /> Conta do ganho (estimativa)</Kicker>
      <div className="grid grid-cols-3 items-end gap-2">
        {fields.map(([label, current], i) => (
          <Field key={label} label={label}>
            <input className={inputClass} inputMode="decimal" value={current}
              onChange={(e) => setNumbers((all) => all.map((v, j) => (j === i ? e.target.value : v)))} />
          </Field>
        ))}
      </div>
      <div>
        <p className="text-4xl font-black tracking-tighter tabular-nums text-primary">{money(gain)}</p>
        <p className="text-xs text-muted-foreground">por mês na mesa, com os números acima</p>
      </div>
      <div className="border-t border-border pt-3 text-sm">
        {unit && even !== null ? (
          <p><b className="tabular-nums">{even}</b> {CALC.unit} pagam o plano {unit.planName} ({money(unit.price)}/mês).</p>
        ) : (
          <p className="text-muted-foreground">{unit ? "Preencha valor e margem para ver o empate." : missing}</p>
        )}
      </div>
    </Card>
  );
}
