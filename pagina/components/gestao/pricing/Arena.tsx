"use client";

// Herói: onde a mensalidade cai entre o que custa atender e o que o cliente ganha.
import { Minus, Plus, Swords, Target } from "lucide-react";
import { motion } from "motion/react";
import Link from "next/link";
import type { ReactNode } from "react";
import { money } from "@/lib/gestao/tenants";
import type { Plan } from "@/lib/gestao/plans";
import { cn } from "@/lib/utils";
import { Btn, Card } from "@/components/imobgrowth/app/ui";
import { Chips } from "../parts";
import { LEVEL_COLOR, priceFor, roi, verdict, type Rival } from "./model";

export type ArenaProps = {
  plan: Plan; live: Plan | undefined; plans: Record<string, string>; onPlan: (id: string) => void;
  onPrice: (value: number) => void; gain: number; estimated: boolean; cost: number; rivals: Rival[];
  niche: string; reason: string;
};

export function Arena({ plan, live, plans, onPlan, onPrice, gain, estimated, cost, rivals, niche, reason }: ArenaProps) {
  const price = plan.monthlyPrice;
  const value = roi(gain, plan.setupPrice, price);
  const v = gain > 0 ? verdict(value) : null;
  const color = LEVEL_COLOR[v?.level ?? "none"];
  const ceil3 = Math.floor(priceFor(3, gain, plan.setupPrice));

  // A escala não depende do preço testado, para não fugir do dedo enquanto arrasta.
  const anchor = Math.ceil(Math.max(gain, ...rivals.map((r) => r.price), (live?.monthlyPrice ?? 0) * 1.5, 150) * 1.08);
  const max = Math.max(anchor, Math.ceil(price));
  const x = (n: number) => `${Math.min(100, Math.max(0, (n / max) * 100))}%`;

  const marks = gain > 0 ? ([5, 3, 1.5] as const).map((t) => ({ t, at: priceFor(t, gain, plan.setupPrice) })).filter((m) => m.at > 0) : [];
  const stops = gain > 0
    ? (() => {
      const pct = (n: number) => Math.min(100, (Math.max(0, n) / max) * 100);
      const floor = pct(cost);
      const good = Math.max(floor, pct(priceFor(3, gain, plan.setupPrice)));
      const warn = Math.max(good, pct(priceFor(1.5, gain, plan.setupPrice)));
      return `linear-gradient(to right, #EF444466 0 ${floor}%, #10B98166 ${floor}% ${good}%, #F59E0B66 ${good}% ${warn}%, #EF444466 ${warn}% 100%)`;
    })()
    : undefined;

  return (
    <Card className="relative overflow-hidden border-primary/40 bg-gradient-to-br from-primary/20 via-card to-card p-5 md:p-8">
      <div aria-hidden className="pointer-events-none absolute -right-24 -top-24 size-96 rounded-full blur-3xl" style={{ backgroundColor: `${color}26` }} />
      <div className="relative space-y-6">
        <div className="flex flex-wrap items-center justify-between gap-2">
          <span className="flex items-center gap-2 text-xs font-bold uppercase tracking-[0.2em] text-primary">
            <Swords className="size-4" /> Arena do preço{niche ? ` · ${niche}` : ""}
          </span>
          {Object.keys(plans).length > 1 && <Chips options={plans} value={plan.id} onChange={onPlan} />}
        </div>

        <div className="flex flex-wrap items-end justify-between gap-5">
          <div>
            <div className="flex items-center gap-3">
              <Step label="Baixar R$ 1" disabled={price <= 0} onClick={() => onPrice(Math.max(0, price - 1))}><Minus className="size-4" /></Step>
              <motion.span key={price} initial={{ opacity: 0.4, y: 8 }} animate={{ opacity: 1, y: 0 }}
                className="text-5xl font-black leading-none tabular-nums tracking-tighter md:text-7xl">
                {money(price)}
              </motion.span>
              <Step label="Subir R$ 1" onClick={() => onPrice(price + 1)}><Plus className="size-4" /></Step>
            </div>
            <p className="mt-2 text-sm text-muted-foreground">
              por mês · {plan.setupPrice > 0 ? `+ ${money(plan.setupPrice)} de implantação` : "sem implantação"}
              {live && live.monthlyPrice !== price && <span className="font-bold text-amber-500"> · no ar: {money(live.monthlyPrice)}</span>}
            </p>
          </div>

          {v && (
            <div className="text-right">
              <div className="text-4xl font-black uppercase leading-none tracking-tight md:text-5xl" style={{ color }}>{v.label}</div>
              <p className="mt-1 text-sm font-semibold">{v.text}</p>
              <p className="text-xs text-muted-foreground">retorno de {value.toFixed(1).replace(".", ",")}x no 1º ano</p>
            </div>
          )}
        </div>

        <div>
          {/* Acima da régua: até onde o preço vai em cada nível de retorno. */}
          <div className="relative h-5 text-[10px] font-bold uppercase text-muted-foreground" aria-hidden>
            {marks.map((m) => (
              <span key={m.t} className="absolute -translate-x-1/2 whitespace-nowrap" style={{ left: x(m.at) }}>
                {String(m.t).replace(".", ",")}x
              </span>
            ))}
          </div>

          <div className="relative h-12">
            <div className="absolute inset-x-0 top-1/2 h-4 -translate-y-1/2 rounded-full bg-muted" style={{ backgroundImage: stops }} />
            {marks.map((m) => <span key={m.t} aria-hidden className="absolute top-2 h-8 w-px bg-foreground/40" style={{ left: x(m.at) }} />)}
            {live && live.monthlyPrice !== price && (
              <span aria-hidden className="absolute top-1/2 size-6 -translate-x-1/2 -translate-y-1/2 rounded-full border-2 border-dashed border-amber-500" style={{ left: x(live.monthlyPrice) }} />
            )}
            <span aria-hidden className="absolute top-1/2 size-8 -translate-x-1/2 -translate-y-1/2 rotate-45 rounded-lg border-4 border-background shadow-lg"
              style={{ left: x(price), backgroundColor: v ? color : "var(--primary)" }} />
            <input type="range" min={0} max={max} step={1} value={Math.round(price)} aria-label="Testar mensalidade"
              onChange={(e) => onPrice(Number(e.target.value))}
              className="absolute inset-0 size-full cursor-grab opacity-0 active:cursor-grabbing" />
          </div>

          {/* Abaixo: concorrentes. Duas alturas para os nomes não se atropelarem. */}
          <div className="relative h-12" aria-label="Preços dos concorrentes">
            {rivals.map((r, i) => (
              <span key={r.name} className={cn("absolute flex -translate-x-1/2 flex-col items-center whitespace-nowrap text-[10px]", i % 2 ? "top-6" : "top-0")}
                style={{ left: x(r.price) }} title={`${r.name}: ${money(r.price)}/mês`}>
                <span className="font-bold">▲ {money(r.price)}</span>
                <span className="max-w-24 truncate text-muted-foreground">{r.name}</span>
              </span>
            ))}
          </div>

          <div className="flex flex-wrap justify-between gap-2 text-xs text-muted-foreground">
            <span>{cost > 0 ? `Piso: ${money(cost)} de custo por cliente` : "Piso: sem custo cadastrado"}</span>
            {!rivals.length && <Link href="/gestao/concorrentes" className="font-semibold text-primary">Cadastrar preços dos concorrentes</Link>}
            <span>{gain > 0 ? `Ele ganha ${money(gain)}/mês${estimated ? " (estimativa)" : ""}` : "Sem a conta do nicho: preencha em Vale a pena"}</span>
          </div>
        </div>

        <div className="flex flex-wrap items-center justify-between gap-3 border-t border-border pt-4">
          <div className="flex flex-wrap gap-x-8 gap-y-2">
            <Split label="Você fica, por cliente" value={money(price - cost)} color={price - cost > 0 ? "#10B981" : "#EF4444"} />
            {gain > 0 && <Split label="Ele fica, depois de pagar você" value={money(gain - price)} color={gain > price ? "#10B981" : "#EF4444"} />}
          </div>
          {ceil3 > 0 && ceil3 > cost && ceil3 !== Math.round(price) && (
            <Btn variant="ghost" onClick={() => onPrice(ceil3)}><Target className="size-4" /> Testar o teto de 3x: {money(ceil3)}</Btn>
          )}
        </div>

        {reason && <p className="border-l-2 border-primary pl-3 text-sm text-muted-foreground"><b className="text-foreground">Por que este preço: </b>{reason}</p>}
      </div>
    </Card>
  );
}

function Step({ label, disabled, onClick, children }: { label: string; disabled?: boolean; onClick: () => void; children: ReactNode }) {
  return (
    <button type="button" aria-label={label} disabled={disabled} onClick={onClick}
      className="flex size-9 cursor-pointer items-center justify-center rounded-full border border-border hover:bg-muted disabled:opacity-40">
      {children}
    </button>
  );
}

function Split({ label, value, color }: { label: string; value: string; color: string }) {
  return (
    <div>
      <div className="text-xs text-muted-foreground">{label}</div>
      <div className="text-2xl font-black tabular-nums" style={{ color }}>{value}</div>
    </div>
  );
}
