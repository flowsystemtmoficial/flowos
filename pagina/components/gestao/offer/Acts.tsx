"use client";

// Atos 1 a 3: a frase, a pilha de valor e os planos.
import { ArrowRight, Check, Gift, Plus, ShieldCheck } from "lucide-react";
import { motion } from "motion/react";
import type { ReactNode } from "react";
import { toNumber } from "@/lib/gestao/business";
import { list, obj, str, texts, type Obj } from "@/lib/gestao/mapping";
import { sheetPrice } from "@/lib/gestao/positioning";
import { money } from "@/lib/gestao/tenants";
import { P } from "@/lib/gestao/product";
import { cn } from "@/lib/utils";
import { Btn, Card } from "@/components/imobgrowth/app/ui";
import { Act, AddButton, EditButton, Kicker } from "../market/parts";
import { MODEL_NAMES, labelOf, sheetPlan, type Edit, type Target } from "./model";

type ActProps = { offer: Obj; edit: Edit; ai: ReactNode };

/** Lacuna clicável da frase. */
function Slot({ target, field, value, edit }: { target: Target; field: string; value: unknown; edit: Edit }) {
  const text = str(value);
  return (
    <button type="button" onClick={() => edit(target, [field])} title={`Editar: ${labelOf(target, field)}`}
      className={cn("cursor-pointer rounded-md border-b-2 px-1 text-left transition hover:bg-primary/15",
        text ? "border-primary/60 text-primary" : "border-dashed border-muted-foreground/50 text-muted-foreground")}>
      {text ? text.replace(/[.;]+$/, "") : `[${labelOf(target, field).toLowerCase()}]`}
    </button>
  );
}

function Fact({ label, value, field, edit, className }: { label: string; value: unknown; field: string; edit: Edit; className?: string }) {
  return (
    <button type="button" onClick={() => edit("value_equation", [field])}
      className={cn("h-full cursor-pointer rounded-2xl border border-border bg-card p-4 text-left transition hover:border-primary", className)}>
      <Kicker>{label}</Kicker>
      <p className={cn("mt-1 whitespace-pre-wrap text-sm", !str(value) && "text-muted-foreground")}>{str(value) || "Clique para preencher."}</p>
    </button>
  );
}

export function Phrase({ offer, edit, ai }: ActProps) {
  const one = obj(offer.one_sentence_offer);
  const value = obj(one.value_equation);
  const slot = (field: string) => <Slot target="one" field={field} value={one[field]} edit={edit} />;
  return (
    <Act id="frase" step={1} title="A frase" question="Para quem é e por que importa?"
      action={<div className="flex flex-wrap gap-2">{ai}<Btn variant="ghost" onClick={() => edit("one")}>Editar</Btn></div>}>
      <Card className="p-5 md:p-8">
        <p className="text-xl font-black leading-relaxed tracking-tight md:text-2xl md:leading-relaxed">
          Ajudamos {slot("target")}, que sofre com {slot("problem")}, a conseguir {slot("result")} com {slot("mechanism")}, sem {slot("old_method")}.
        </p>
        {!!str(one.sentence) && <p className="mt-4 border-l-2 border-primary pl-3 text-sm text-muted-foreground">{str(one.sentence)}</p>}
      </Card>

      <div className="grid items-stretch gap-3 md:grid-cols-[1fr_auto_1fr]">
        <Fact label="Antes: o problema eliminado" field="problem_eliminated" value={value.problem_eliminated} edit={edit} className="border-red-500/30 bg-red-500/5" />
        <ArrowRight aria-hidden className="size-6 rotate-90 self-center justify-self-center text-primary md:rotate-0" />
        <Fact label="Depois: o resultado criado" field="result_created" value={value.result_created} edit={edit} className="border-emerald-500/30 bg-emerald-500/5" />
      </div>
      <div className="grid gap-3 md:grid-cols-2">
        <Fact label="Impacto no bolso" field="financial_impact" value={value.financial_impact} edit={edit} />
        <Fact label="Por que agora" field="why_now" value={value.why_now} edit={edit} />
      </div>
    </Act>
  );
}

export function Stack({ offer, edit, ai }: ActProps) {
  const items = texts(offer.deliverables);
  const bonuses = texts(offer.bonuses);
  const price = sheetPrice(offer);
  return (
    <Act id="pilha" step={2} title="A pilha de valor" question="O que o cliente leva por esse preço?"
      action={<div className="flex flex-wrap gap-2">{ai}<Btn variant="ghost" onClick={() => edit("offer", ["deliverables", "bonuses", "price", "guarantee"])}>Editar</Btn></div>}>
      <div className="mx-auto max-w-3xl space-y-2">
        {!items.length && <div className="flex justify-center"><AddButton label="O que está incluído" onClick={() => edit("offer", ["deliverables"])} /></div>}
        {items.map((item, i) => (
          <motion.div key={i} initial={{ opacity: 0, y: 14 }} whileInView={{ opacity: 1, y: 0 }} viewport={{ once: true }} transition={{ delay: i * 0.06 }}
            className={cn("flex items-center gap-3 rounded-xl border p-3", i < 5 ? "border-primary/40 bg-primary/10" : "border-border bg-card")}>
            <span className="grid size-8 shrink-0 place-items-center rounded-lg bg-primary/20 text-sm font-black text-primary">{i + 1}</span>
            <p className="flex-1 text-sm font-semibold">{item}</p>
            {i >= 5 && <span className="text-[11px] text-muted-foreground">fora da folha</span>}
          </motion.div>
        ))}
        {bonuses.map((bonus, i) => (
          <div key={i} className="flex items-center gap-3 rounded-xl border border-dashed border-amber-500/60 bg-amber-500/10 p-3">
            <Gift aria-hidden className="size-5 shrink-0 text-amber-500" />
            <p className="flex-1 text-sm font-semibold"><span className="text-amber-500">Bônus:</span> {bonus}</p>
          </div>
        ))}
        <div className="grid gap-4 rounded-2xl border-2 border-primary bg-card p-5 shadow-lg shadow-primary/20 sm:grid-cols-[auto_1fr] sm:items-center">
          <button type="button" onClick={() => edit("offer", ["price"])} className="cursor-pointer text-left">
            <Kicker>Tudo isso por</Kicker>
            <p className="text-2xl font-black tracking-tight md:text-3xl">{price || "preço a definir"}</p>
          </button>
          <button type="button" onClick={() => edit("offer", ["guarantee"])}
            className="flex cursor-pointer items-start gap-2 text-left text-sm sm:border-l sm:border-border sm:pl-4">
            <ShieldCheck aria-hidden className="size-6 shrink-0 text-emerald-500" />
            <span className={cn(!str(offer.guarantee) && "text-muted-foreground")}>{str(offer.guarantee) || "Sem garantia. Quem assume o risco?"}</span>
          </button>
        </div>
      </div>
    </Act>
  );
}

export function Plans({ offer, edit, ai, onPlan }: ActProps & { onPlan: (index: number) => void }) {
  const plans = list(offer.plans);
  const featured = sheetPlan(offer);
  const featuredName = str(featured?.name).toLowerCase();
  return (
    <Act id="planos" step={3} title="Os planos" question="Como o cliente escolhe quanto de ajuda quer?"
      action={<div className="flex flex-wrap gap-2">{ai}<Btn variant="ghost" onClick={() => onPlan(plans.length)}><Plus className="size-4" /> Plano</Btn></div>}>
      {!plans.length && <Card className="border-dashed text-center text-sm text-muted-foreground">Nenhum plano. Sem plano, a folha usa o preço da oferta.</Card>}
      <div className="grid items-stretch gap-4 pt-3 md:grid-cols-2 xl:grid-cols-3">
        {plans.map((plan, i) => {
          const on = !!featuredName && str(plan.name).toLowerCase() === featuredName;
          const setup = toNumber(plan.setup_price), monthly = toNumber(plan.monthly_price);
          return (
            <div key={i} className={cn("relative flex flex-col gap-3 rounded-2xl border p-5",
              on ? "border-primary bg-primary/10 shadow-xl shadow-primary/25" : "border-border bg-card")}>
              {on && <span className="absolute -top-3 left-5 rounded-full bg-primary px-3 py-1 text-[11px] font-black uppercase tracking-wider text-primary-foreground">Vai na folha</span>}
              <div className="flex items-start justify-between gap-2">
                <div>
                  <Kicker>{MODEL_NAMES[str(plan.model)] ?? str(plan.model)}</Kicker>
                  <h3 className="text-xl font-black">{str(plan.name) || "Sem nome"}</h3>
                </div>
                <EditButton label={`Editar plano ${str(plan.name)}`} onClick={() => onPlan(i)} />
              </div>
              <div>
                <p className="text-4xl font-black tabular-nums tracking-tight">{money(monthly)}<span className="text-sm font-semibold text-muted-foreground"> /mês</span></p>
                <p className="text-xs text-muted-foreground">{setup > 0 ? `+ ${money(setup)} de implementação` : "Sem taxa de implementação"}</p>
              </div>
              {!!str(plan.headline) && <p className="text-sm text-muted-foreground">{str(plan.headline)}</p>}
              <ul className="space-y-1.5 border-t border-border pt-3 text-sm">
                {texts(plan.bullets).map((b, j) => (
                  <li key={j} className="flex gap-2"><Check aria-hidden className="mt-0.5 size-4 shrink-0 text-primary" />{b}</li>
                ))}
              </ul>
              {!on && (
                <button type="button" onClick={() => edit("client_page", ["plan_name"])}
                  className="mt-auto cursor-pointer text-left text-xs font-semibold text-muted-foreground hover:text-primary">
                  Trocar o plano da folha do {P.customer}
                </button>
              )}
            </div>
          );
        })}
      </div>
    </Act>
  );
}
