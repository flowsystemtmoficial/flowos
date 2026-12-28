"use client";

// Ato 4: a conta do cliente e a conta do negócio, ao vivo.
import { useState, type ReactNode } from "react";
import { toNumber } from "@/lib/gestao/business";
import { list, obj, str, type Obj } from "@/lib/gestao/mapping";
import { money } from "@/lib/gestao/tenants";
import { P } from "@/lib/gestao/product";
import { cn } from "@/lib/utils";
import { Btn, Card } from "@/components/imobgrowth/app/ui";
import { Act, Kicker } from "../market/parts";
import { FIELDS, GAIN, GOAL, goalOf, sheetPlan, type Edit } from "./model";

function Slider({ label, value, min, max, step = 1, format = String, onChange }: {
  label: string; value: number; min: number; max: number; step?: number; format?: (v: number) => string; onChange: (v: number) => void;
}) {
  return (
    <label className="block space-y-1">
      <span className="flex items-baseline justify-between gap-2 text-xs text-muted-foreground">
        {label}<b className="text-sm tabular-nums text-foreground">{format(value)}</b>
      </span>
      <input type="range" className="w-full cursor-pointer accent-primary" min={min} max={Math.max(max, value)} step={step} value={value}
        onChange={(e) => onChange(Number(e.target.value))} />
    </label>
  );
}

function ClientMath({ offer }: { offer: Obj }) {
  const plans = list(offer.plans);
  const featured = sheetPlan(offer);
  const [index, setIndex] = useState(() => Math.max(0, plans.findIndex((p) => str(p.name) === str(featured?.name))));
  const [gain, setGain] = useState(GAIN.value);
  const plan = plans[index] ?? plans[0];
  const monthly = plan ? toNumber(plan.monthly_price) : toNumber(offer.price);
  const sales = monthly > 0 ? Math.ceil(monthly / gain) : 0;
  const every = sales > 0 ? 30 / sales : 0;
  // Menos vendas para empatar = arco mais verde. 60 por mês enche o medidor.
  const load = Math.min(1, sales / 60);
  const tone = sales <= 15 ? "text-emerald-500" : sales <= 35 ? "text-amber-500" : "text-red-500";

  return (
    <Card className="space-y-4 p-5">
      <div>
        <Kicker>Para o cliente</Kicker>
        <h3 className="font-bold">{GAIN.how} {GAIN.sale}s pagam a mensalidade?</h3>
      </div>
      {plans.length > 1 && (
        <div className="flex flex-wrap gap-2">
          {plans.map((p, i) => (
            <button key={i} type="button" aria-pressed={p === plan} onClick={() => setIndex(i)}
              className={cn("cursor-pointer rounded-full border px-3 py-1 text-xs font-semibold", p === plan ? "border-primary bg-primary/15" : "border-border text-muted-foreground")}>
              {str(p.name)}
            </button>
          ))}
        </div>
      )}
      <div className="relative mx-auto w-full max-w-xs">
        <svg viewBox="0 0 100 56" aria-hidden className={cn("w-full", tone)}>
          <path d="M 8 50 A 42 42 0 0 1 92 50" fill="none" stroke="currentColor" strokeWidth="8" strokeLinecap="round" className="opacity-15" />
          {sales > 0 && (
            <path d="M 8 50 A 42 42 0 0 1 92 50" fill="none" stroke="currentColor" strokeWidth="8" strokeLinecap="round"
              pathLength={1} strokeDasharray={`${load} 1`} className="transition-[stroke-dasharray] duration-300" />
          )}
        </svg>
        <div className="absolute inset-x-0 bottom-0 text-center">
          <p className={cn("text-5xl font-black tabular-nums", tone)}>{sales || "?"}</p>
        </div>
      </div>
      <p className="text-center text-sm">
        {sales > 0
          ? <>{GAIN.sale}s a mais por mês pagam {money(monthly)}. É <b>{every >= 1 ? `1 a cada ${every.toLocaleString("pt-BR", { maximumFractionDigits: 1 })} dias` : `${(1 / every).toLocaleString("pt-BR", { maximumFractionDigits: 1 })} por dia`}</b>.</>
          : "Defina a mensalidade para fazer a conta."}
      </p>
      <Slider label={`Quanto sobra para o cliente em cada ${GAIN.sale}`} value={gain} min={GAIN.min} max={GAIN.max} step={GAIN.step} format={money} onChange={setGain} />
      <p className="text-[11px] text-muted-foreground">Só simulação: não grava nada.</p>
    </Card>
  );
}

function BusinessMath({ offer, busy, onSave }: { offer: Obj; busy: boolean; onSave: (meta: Obj) => void }) {
  const base = goalOf(offer);
  const [draft, setDraft] = useState<Partial<typeof base>>({});
  const v = { ...base, ...draft };
  const changed = Object.keys(draft).length > 0;
  const entries = v.setup * v.novos, recurring = v.mrr * v.ativos, total = entries + recurring;
  const missing = total < GOAL && v.mrr > 0 ? Math.ceil((GOAL - total) / v.mrr) : 0;
  const pct = (n: number) => `${Math.min(100, (n / GOAL) * 100)}%`;

  return (
    <Card className="space-y-4 p-5">
      <div className="flex items-start justify-between gap-2">
        <div>
          <Kicker>Para o negócio</Kicker>
          <h3 className="font-bold">O caminho até {money(GOAL)} por mês</h3>
        </div>
        {!base.saved && <span className="rounded-full border border-amber-500/60 px-2 py-0.5 text-[11px] font-bold text-amber-500">exemplo</span>}
      </div>
      <div>
        <p className="text-4xl font-black tabular-nums tracking-tight">{money(total)}</p>
        <div className="mt-2 flex h-3 overflow-hidden rounded-full bg-muted" role="img" aria-label={`${Math.round((total / GOAL) * 100)}% da meta`}>
          <div className="bg-primary transition-all" style={{ width: pct(recurring) }} />
          <div className="bg-primary/40 transition-all" style={{ width: pct(entries) }} />
        </div>
        <p className="mt-1 text-xs text-muted-foreground">
          {money(recurring)} recorrentes + {money(entries)} em entradas · {Math.round((total / GOAL) * 100)}% da meta
          {missing > 0 && <> · faltam <b className="text-foreground">{missing} clientes</b></>}
        </p>
      </div>
      <Slider label="Implementação por cliente" value={v.setup} min={0} max={10000} format={money} onChange={(setup) => setDraft({ ...draft, setup })} />
      <Slider label="Mensalidade média" value={v.mrr} min={0} max={3000} format={money} onChange={(mrr) => setDraft({ ...draft, mrr })} />
      <Slider label="Clientes novos por mês" value={v.novos} min={0} max={50} onChange={(novos) => setDraft({ ...draft, novos })} />
      <Slider label="Clientes recorrentes ativos" value={v.ativos} min={0} max={500} onChange={(ativos) => setDraft({ ...draft, ativos })} />
      <Btn variant="ghost" className="w-full" disabled={busy || (base.saved && !changed)} onClick={() => {
        onSave({ setup_medio: String(v.setup), mrr_medio: String(v.mrr), novos_clientes: String(v.novos), clientes_recorrentes: String(v.ativos) });
        setDraft({});
      }}>Salvar como meta</Btn>
    </Card>
  );
}

export function Numbers({ offer, busy, edit, ai, onSaveMeta }: {
  offer: Obj; busy: boolean; edit: Edit; ai: ReactNode; onSaveMeta: (meta: Obj) => void;
}) {
  const roi = obj(obj(offer.one_sentence_offer).roi_logic);
  return (
    <Act id="conta" step={4} title="A conta fecha?" question={`Para o ${P.customer} e para o negócio.`} action={<div className="flex flex-wrap gap-2">{ai}</div>}>
      <div className="grid gap-4 lg:grid-cols-2">
        <ClientMath offer={offer} />
        <BusinessMath offer={offer} busy={busy} onSave={onSaveMeta} />
      </div>
      <div className="grid gap-3 sm:grid-cols-2 xl:grid-cols-4">
        {FIELDS.roi_logic.fields.map(([key, label]) => (
          <button key={key} type="button" onClick={() => edit("roi_logic", [key])}
            className="cursor-pointer rounded-2xl border border-border bg-card p-4 text-left transition hover:border-primary">
            <Kicker>{label}</Kicker>
            <p className={cn("mt-1 whitespace-pre-wrap text-sm", !str(roi[key]) && "text-muted-foreground")}>{str(roi[key]) || "Clique para preencher."}</p>
          </button>
        ))}
      </div>
    </Act>
  );
}
